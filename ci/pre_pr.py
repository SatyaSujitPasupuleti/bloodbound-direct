"""Fail-closed preflight for reviewed local work. Never commits, pushes or creates PRs."""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys

def run(*args):
    subprocess.run(args,check=True)

def git(*args):
    return subprocess.check_output(["git",*args],text=True).strip()

def require(condition, message):
    if not condition:
        sys.exit(message)

def snapshot():
    require(not git("ls-files","--others","--exclude-standard"), "Review untracked files first.")
    run("git","diff","--exit-code","--quiet")
    subprocess.run(["git","diff","--cached","--check"],stdout=subprocess.DEVNULL,check=True)
    return git("write-tree")

def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--audit",action="store_true",help="inspect the proposed index, no PR clearance")
    group.add_argument("--pr",metavar="BASE",help="target branch or pinned revision")
    parser.add_argument("--answers",type=Path,help="blind reviewer answers, outside the repository")
    args = parser.parse_args()
    require(Path("ci/pre_pr.py").resolve()==Path(__file__).resolve(),"Run at the repository root.")
    python = (sys.executable,"-I","-B")
    tree = snapshot()
    privacy = runpy.run_path("ci/privacy.py")
    branch = git("branch","--show-current")
    require(not privacy["issues"]("branch",branch.encode()),"Review branch name for private data.")
    for test in ["eval.py","test_privacy.py","test_submission.py"]:
        run(*python,"ci/"+test)
    run(*python,"ci/reviewer_eval.py","--self-test")
    if args.pr:
        head = git("rev-parse","--verify","HEAD")
        target = git("rev-parse","--verify","--end-of-options",args.pr+"^{commit}")
        base = git("merge-base",target,head)
        require(head != base, "No proposed commits.")
        require(tree == git("rev-parse","HEAD^{tree}"), "PR requires a clean committed tree.")
        require(not privacy["audit"](tree,target+".."+head),"Privacy review failed.")
        # Run the comparison policy from the target, never a replacement from the PR.
        policy = git("show",target+":ci/guard.py")
        subprocess.run([*python,"-",base,head],input=policy,text=True,check=True)
        require(args.answers and args.answers.is_file() and Path.cwd() not in args.answers.resolve().parents,
                "Supply independent answers from outside the checkout.")
        grader = git("show",target+":ci/reviewer_eval.py")
        subprocess.run([*python,"-",str(args.answers.resolve())],input=grader,text=True,check=True)
    else:
        require(not privacy["audit"](tree),"Privacy review failed.")
    if args.audit:
        for field in ("GIT_AUTHOR_IDENT","GIT_COMMITTER_IDENT"):
            require(git("var",field).startswith("Bloodbound Contributors <contributors@"+"bloodbound.invalid> "),
                    "Check the repository-local Git identity before staging a release.")
    run("bash","scripts/verify.sh")
    run("bash","scripts/check-targets.sh")
    require(tree == snapshot(), "The tested tree changed. Repeat the evaluation.")
    if args.pr:
        require(head == git("rev-parse","HEAD") and target == git("rev-parse","--verify","--end-of-options",args.pr+"^{commit}"),
                "PR head or base changed. Repeat the evaluation.")
        print("Evaluations passed for",head,"against",target,"Independent review is still required.")
    else:
        print("Index audit passed for",tree,"No publication authorization.")

if __name__ == "__main__":
    main()
