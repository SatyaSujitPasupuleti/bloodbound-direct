"""All examples are synthetic. Check line-level detection without emitting values."""
import runpy
import contextlib
import io
from pathlib import Path

privacy = runpy.run_path(str(Path(__file__).with_name("privacy.py")))
issues = privacy["issues"]
cases = [
    ("tests/sample.csv","private", "unreviewed resource"),
    ("resources/spines.tar.gz","replacement", "private artifact"),
    ("resources/Bloodbound.svg","<svg/>", "private artifact"),
    (".cache/artwork/file","local", "private artifact"),
    ("README.md", "A local shelf", None),
    ("tests/profile.blood", "a"+"@example.org", None),
    ("private.txt", "reader"+"@"+"mail.example", "email"),
    ("App.swift", "let path = /"+"Users/"+"someone/books", "home path"),
    ("file.md", "github_pat_"+"A"*50, "provider token"),
    ("notes.md", "-----BEGIN "+"OPENSSH PRIVATE KEY-----", "private key"),
    ("Config.swift", 'let token = "'+'Q'*24+'"', "literal credential"),
    ("example.md", "://".join(["https","u:p"+"@"+"example.org"]), "embedded login"),
    ("prototype/.hidden", "do not stage", "private artifact"),
    ("folder/backup.epub", "book", "private artifact"),
    (".github/CODEOWNERS", "* @"+"individual", "personal owner"),
    ("foo.swift", "abc\u202e", "hidden control"),
    ("script.md", "abc\0", "opaque file or link"),
]
for path,body,want in cases:
    labels = {name for name,_ in issues(path,body.encode())}
    if (want and want not in labels) or (not want and labels):
        raise RuntimeError((path,want,labels))
print(len(cases),"privacy controls passed")

filename = "name"+"@"+"mail.example"
output = io.StringIO()
with contextlib.redirect_stdout(output):
    privacy["report"](issues(filename,b"\0"))
if filename in output.getvalue() or "opaque" not in output.getvalue():
    raise RuntimeError("Unsafe reporting of a flagged binary")
print("Opaque file redaction passed")

identity = "Bloodbound Contributors <contributors@" + "bloodbound.invalid>"
if issues("commit", (identity + "\n" + identity).encode()):
    raise RuntimeError("Project identity incorrectly blocked")
for path, value in [("commit", identity.replace("contributors", "reader")),
                    ("commit", "a\nb\n" + identity), ("README.md", identity)]:
    if ("email", value.count("\n")+1) not in issues(path, value.encode()):
        raise RuntimeError("Commit identity allowance is too broad")
print("Commit identity scope passed")
