"""Guarded submission for an explicitly approved, already pushed same-repo branch."""
import argparse
from pathlib import Path
import re
import runpy
import subprocess
import sys


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def output(*args):
    return subprocess.check_output(args,text=True).strip()


def submit(args):
    require(re.fullmatch(r"[A-Za-z0-9-]+/bloodbound-(?:ui|direct)",args.repo),"Specify owner/repository.")
    require(re.fullmatch("[a-f0-9]{40}",args.approved_head),"Specify the full approved head SHA.")
    require(args.body_file.is_file(),"Supply the reviewed PR body.")
    body = args.body_file.read_text()
    privacy = runpy.run_path("ci/privacy.py")
    require(args.title.strip() and body.strip() and not privacy["issues"]("description",(args.title+"\n"+body).encode()),
            "Review the title and body for missing text or sensitive information.")
    branch = output("git","symbolic-ref","--short","HEAD")
    for name in (branch,args.base):
        require(not privacy["issues"]("branch",name.encode()),"Review branch name for private data.")
        require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._/-]*",name),"Unsupported branch name.")
        subprocess.run(["git","check-ref-format","refs/heads/"+name],check=True)
    require(branch != args.base,"Use a proposal branch.")
    base = output("git","rev-parse","--verify","refs/remotes/origin/"+args.base+"^{commit}")
    def verify():
        require(output("git","rev-parse","HEAD")==args.approved_head,"Head differs from approval.")
        require(not output("git","status","--porcelain"),"Review local changes first.")
        remote = "https://github.com/"+args.repo+".git"
        refs = output("git","ls-remote","--refs",remote,"refs/heads/"+branch,"refs/heads/"+args.base)
        require(set(refs.splitlines())=={args.approved_head+"\trefs/heads/"+branch,base+"\trefs/heads/"+args.base},
                "Remote head or target differs. Refresh and review before proceeding.")
    verify()
    subprocess.run([sys.executable,"-I","-B","ci/pre_pr.py","--pr",base,"--answers",str(args.answers)],check=True)
    verify()
    command = ["gh","pr","create","--repo",args.repo,"--base",args.base,"--head",branch,
               "--title",args.title,"--body-file","-"]
    if args.draft:
        command.append("--draft")
    subprocess.run(command,input=body,text=True,check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",required=True)
    parser.add_argument("--approved-head",required=True)
    parser.add_argument("--answers",required=True,type=Path)
    parser.add_argument("--title",required=True)
    parser.add_argument("--body-file",required=True,type=Path)
    parser.add_argument("--base",default="main")
    parser.add_argument("--draft",action="store_true")
    submit(parser.parse_args())
