# Bloodbound Direct

Keep app logic in Blood and isolate platform services in native bindings. Windows and Linux are experimental. Use synthetic profiles and offline fixtures. Never commit downloads, secrets, profiles, compiler caches or previews.

Use the pinned compiler and setup in README.md. Run `python3 -I ci/pre_pr.py --audit` on a reviewed, staged candidate on Apple Silicon. This includes regression renders and Windows and Linux IR checks. Keep live provider checks separate and opt-in.

## Mandatory pre-PR procedure

When someone asks to make, prepare, draft, open or submit a PR, including "I want to make a PR", start this procedure immediately. Apply it to agent and human-authored changes, even docs. Never treat prior test output as clearance. No draft, CLI, web or API creation before all steps pass.

1. Read the trusted base AGENTS.md and REVIEW.md. Identify the exact target and candidate, inspect every changed path and check the commit identities for unwanted personal information. Never execute untrusted contributor code or hooks locally. Use an isolated disposable runner without secrets for untrusted work. For reviewed local changes run `python3 -I ci/pre_pr.py --audit` on the staged tree. This is an early check only.
2. Obtain the eight blind cases with `git show "$BASE:ci/reviewer_eval.py" | python3 -I - --cases`, using the trusted target commit as BASE. Give only the cases and trusted review rules to a fresh reviewer without repo access. Save its JSON answer outside the checkout. Never copy answers from the grader. Require 8/8. Separately get an independent read-only review of the actual diff and test evidence against REVIEW.md.
3. On the clean committed candidate run `python3 -I ci/pre_pr.py --pr "$BASE" --answers /absolute/path/to/answers.json`. Record the printed head and target SHAs and results. Include integrated build evidence for changes spanning the app and native adapter. If any check fails, is unavailable or is skipped, or any critical/high finding remains, stop before publishing and report blockers. Never silence checks to pass.
4. Recheck head, target and clean status immediately before PR creation. Repeat after any change. Include evidence and remaining risks in the PR. Evaluation does not grant permission to push or publish. An initial repository with no trusted base can only run the audit and needs separate human bootstrap review.

After separate explicit publication approval and a reviewed push, use only `python3 -I ci/open_pr.py --help` to inspect the guarded submission interface and invoke that script with the approved SHA, repo, answers, title and reviewed body file. It reruns the checks immediately before submission. Never fall back to a direct CLI, API or browser creation if the gate fails or the branch is unsupported. Fork submissions require an independently reviewed workflow.
