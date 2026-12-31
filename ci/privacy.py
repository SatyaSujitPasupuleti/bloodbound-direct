"""Inspect proposed Git objects. Only print issue classes and line numbers."""
from pathlib import PurePosixPath
import hashlib
import json

PINS = {
    "tests/sample.csv": "fe31bdbb0953c93185e7934b2adbfecbe36cae984c8c39eab6d1ad743db53e75"
}

import re
import subprocess
import sys

RULES = {
    "home path": r"(?:/(?:Users|home)/|[a-z]:[\\/]Users[\\/])[^\s/]+",
    "private key": r"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----",
    "provider token": r"(?:gh[pousr]_[a-z0-9]{30,}|github_pat_[\w]{40,}|(?:A[KS]IA)[A-Z0-9]{16}|sk-[\w-]{24,}|xox[baprs]-[\w-]{12,}|AIza[\w-]{35}|eyJ[\w-]{12,}\.[\w-]{12,}\.[\w-]{10,})",
    "literal credential": r"""(?:password|passwd|api[_-]?key|client[_-]?secret|access[_-]?token|token|secret|user[_-]?key)["']?\s*[:=]\s*["']?[a-z0-9_+./=-]{12,}|bearer\s+[a-z0-9._-]{12,}""",
    "embedded login": r"https?://[^/\s]+@",
    "hidden control": r"[\u202a-\u202e\u2066-\u2069\u200b\ufeff]",
}
PATTERNS = {k:re.compile(v,re.I) for k,v in RULES.items()}
EMAIL = re.compile(r"[\w.+-]+@[\w.-]+\.[a-zA-Z]{2,}")
DEMO = {"example@kindle.com","example@notkindle.com","example@kindle.com.example.org","other@example.org","a+b@example.org","a@example.org","reader@kindle.com","reader_1@kindle.com",
        "name@kindle.com.other.org","a@kindle.com","b@kindle.com"}
FORBIDDEN = {".cache",".env",".ssh","prototype",".build","node_modules","private","credentials.json",".ds_store"}


def issues(name, data, mode="100644"):
    if name in PINS:
        if mode == "100644" and hashlib.sha256(data).hexdigest() == PINS[name]:
            return []
        return [("unreviewed resource",0)]
    found = []
    path = PurePosixPath(name.lower())
    if any(p in FORBIDDEN or p.startswith(".env.") for p in path.parts) or path.suffix in {
        ".svg",".png",".jpeg",".jpg",".webp",".rgba",".icns",".heic",".gif",".avif",".epub",".sqlite",".db",".log",".key",".p12",".pem",".mobileprovision",".zip",".csv",".app",".tar",".gz",".pfx",".kdbx"
    }:
        found.append(("private artifact",0))
    if mode not in ("100644","100755") or len(data)>2000000 or b"\x00" in data:
        return found+[("opaque file or link",0)]
    try:
        lines = data.decode("utf-8").splitlines()
    except UnicodeError:
        return found+[("invalid text",0)]
    for i,line in enumerate([name]+lines):
        # Only the exact reserved example URLs in negative tests are exempt.
        if name == "tests/profile.blood":
            line = re.sub(r'https[:]//(?:example[.]org@evil[.]org/book|user@example[.]org/file)(?=")', '', line)
        for label,rx in PATTERNS.items():
            if rx.search(line):
                found.append((label,i))
        for address in EMAIL.findall(line):
            if name == "commit" and i in (1,2) and line == "Bloodbound Contributors <contributors@"+"bloodbound.invalid>":
                continue
            if not (name in ("tests/profile.blood","tests/test-account.c","scripts/check-mail.sh","src/views.blood","tests/test-mail.m","ci/privacy.py") and address in DEMO) and not address.endswith("@users.noreply.github.com"):
                found.append(("email",i))
        if name.lower().endswith("codeowners") and re.search(r"(?<!\S)@[\w-]+(?:\s|$)",line):
            found.append(("personal owner",i))
    return found


def git(*args):
    return subprocess.check_output(["git",*args])


def report(hits):
    # Never echo the filename, branch name, matched value or source line.
    print(json.dumps({"privacy_findings":hits[:10]}))


def scan(tree,seen):
    failures = 0
    for row in git("ls-tree","-rz",tree).split(b"\0"):
        if not row:
            continue
        meta,raw = row.split(b"\t",1)
        mode,_,oid = meta.decode().split()
        if (raw,mode,oid) in seen:
            continue
        seen.add((raw,mode,oid))
        name = raw.decode()
        data = b"\0"
        if mode in ("100644","100755") and int(git("cat-file","-s",oid)) <= 2000000:
            data = git("cat-file","blob",oid)
        hits = issues(name,data,mode)
        if hits:
            report(hits)
            failures += 1
    return failures


def audit(tree,rev_range=None):
    seen = set()
    count = scan(tree,seen)
    if rev_range:
        for sha in git("rev-list",rev_range).decode().splitlines():
            metadata = git("show","-s","--format=%an <%ae>%n%cn <%ce>%n%B",sha)
            if issues("commit",metadata):
                print("Inspect identity or message in",sha[:12])
                count += 1
            count += scan(sha,seen)
    print("Privacy check:",len(seen),"unique file versions,",count,"flagged items")
    return count


if __name__ == "__main__":
    if len(sys.argv)==1:
        sys.exit(bool(audit(git("write-tree").decode().strip())))
    if len(sys.argv)!=3 or any(not re.fullmatch("[a-f0-9]{40}",x) for x in sys.argv[1:]):
        sys.exit("Provide base and head commit SHAs, or no arguments for the index")
    base,head = sys.argv[1:]
    sys.exit(bool(audit(head,base+".."+head)))
