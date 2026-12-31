"""Read Git objects only. Run the trusted base version with a PR base and head SHA."""
import difflib
import json
import re
import subprocess
import sys
from pathlib import PurePosixPath

RISK = {
    "process": r"\b(?:Process|NSTask|NSAppleScript|dlopen|posix_spawn|system|popen|eval|exec|execve|UnsafeMutableRawPointer)\s*[.(]|\b(?:curl|wget)\b|/bin/(?:ba|z)?sh",
    "credentials": r"\b(?:CredReadW|secret_password_lookup_sync|SecItem\w+|SessionStore\.shared|ProcessInfo\.processInfo\.environment|UserDefaults\.standard\.set|HTTPCookieStorage)\b|\b(?:print|NSLog|logger\.\w+)\(.*(?:token|password|secret|cookie)",
    "network": r"https?://|\b(?:curl_easy_\w+|WinHttp\w+|URLSession|URLRequest|WKWebView|NWConnection|URLComponents)\b|\.dataTask\(|\b(?:Cookie|Authorization)\b",
    "test bypass": r"\b(?:XCTSkip|exit\s*\(0\)|continue-on-error|skipTests|disable-testing|unsafeFlags)\b|\|\|\s*true",
    "secret": r"-----BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,}",
    "hidden control": r"[\u202a-\u202e\u2066-\u2069\u200b\ufeff]",
}
SENSITIVE = (".github/", ".claude/", "ci/", "AGENTS.md", "CLAUDE.md", "REVIEW.md",
             ".git", "SECURITY.md", "scripts/", "resources/", "src/bridge", "src/adapter", "src/account", "src/network", "src/download", "src/extensions", "src/import")


def evaluate(path, old, new, mode="100644"):
    if mode not in ("100644","100755"):
        return {"symlink or submodule"}
    if new is None:
        return {"deleted or renamed file"}
    if len(new) > 2_000_000 or b"\0" in new:
        return {"binary or oversized file"}
    try:
        before = (old or b"").decode().splitlines()
        after = new.decode().splitlines()
    except UnicodeError:
        return {"non-UTF8 file"}
    issues = set()
    if path.startswith(SENSITIVE) or mode == "100755":
        issues.add("review controls or executable")
    if path != "LICENSE" and PurePosixPath(path).suffix not in {".m",".c",".h",".cmd",".svg",".tsv",".md",".blood",".json",".sql",".py",".sh",".yml"}:
        issues.add("unexpected file type")
    if path == "resources/catalog.json":
        issues.add("bundled catalog changed")
    if path.startswith(("manifests/", "examples/")):
        issues.add("provider manifest changed")
    if path.endswith(("SessionStore.swift","Library.swift","KindleStore.swift","Extensions.swift","Account.swift")):
        issues.add("provider trust boundary")
    # Compare lines separately so comments or fixture text cannot be commands.
    for i,line in enumerate(difflib.unified_diff(before, after, n=0)):
        if i < 2:
            continue
        if line.startswith("-") and (path.startswith("tests/") or path.endswith("NativeSource.swift") or
                                      re.search(r"\b(?:assert|precondition|guard|checkCancellation|test)\b",line)):
            issues.add("removed test or guard")
        if not line.startswith("+"):
            continue
        for label, pattern in RISK.items():
            if path.endswith(".md") and label not in ("secret","hidden control"):
                continue
            if re.search(pattern,line,re.I):
                issues.add(label)
    return issues


def git(*args):
    return subprocess.check_output(["git",*args])


def tree(sha):
    if not re.fullmatch("[a-f0-9]{40}",sha):
        raise ValueError("expected a full commit SHA")
    entries = {}
    for row in git("ls-tree","-rz",sha).split(b"\0"):
        if row:
            meta,path = row.split(b"\t",1)
            mode,_,oid = meta.decode().split()
            entries[path.decode()] = (mode,oid)
    return entries


def content(entry):
    if not entry:
        return None
    if entry[0] not in ("100644","100755") or int(git("cat-file","-s",entry[1])) > 2_000_000:
        return b"\0"
    return git("cat-file","blob",entry[1])


def main(base, head):
    a,b = tree(base),tree(head)
    alerts = {}
    for path in sorted(a.keys() | b.keys()):
        if a.get(path) == b.get(path):
            continue
        reasons = evaluate(path,content(a.get(path)),content(b.get(path)),b.get(path,("100644",))[0])
        if reasons:
            alerts[path] = sorted(reasons)
    print(json.dumps({"review_required":alerts},indent=2,ensure_ascii=True))
    return int(bool(alerts))


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
