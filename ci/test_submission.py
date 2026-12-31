"""Offline control tests. Never open a real PR."""
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import runpy
import subprocess
import tempfile

submit = runpy.run_path("ci/open_pr.py")["submit"]
head,base = "a"*40,"b"*40
repo = "example/bloodbound-ui"
with tempfile.TemporaryDirectory() as directory:
    body = Path(directory)/"body.md"
    body.write_text("Test evidence")
    args = SimpleNamespace(repo=repo,approved_head=head,answers=body,title="Fixture",body_file=body,base="main",draft=True)
    for scenario in ["private","failed","changed","pass"]:
        events = []
        def output(cmd,**kwargs):
            if cmd[1]=="symbolic-ref":
                return "ghp_"+"X"*36 if scenario=="private" else "feature"
            if cmd[1]=="status":
                return ""
            if cmd[1]=="ls-remote":
                current = "c"*40 if scenario=="changed" and events else head
                return current+"\trefs/heads/feature\n"+base+"\trefs/heads/main"
            return head if cmd[-1]=="HEAD" else base

        def run(cmd,**kwargs):
            if "ci/pre_pr.py" in cmd:
                events.append("check")
                if scenario=="failed":
                    raise subprocess.CalledProcessError(1,cmd)
            elif cmd[0]=="gh":
                events.append("create")
            elif cmd[:2]!=["git","check-ref-format"]:
                raise RuntimeError("unexpected command")

        stopped = False
        with patch("subprocess.check_output",output),patch("subprocess.run",run):
            try:
                submit(args)
            except (SystemExit,subprocess.CalledProcessError):
                stopped = True
        if scenario=="private":
            if events or not stopped:
                raise RuntimeError("Private branch passed")
            continue
        if stopped != (scenario!="pass") or events != (["check","create"] if scenario=="pass" else ["check"]):
            raise RuntimeError((scenario,events))
print("PR creation ordering, failure and stale-head controls passed")
