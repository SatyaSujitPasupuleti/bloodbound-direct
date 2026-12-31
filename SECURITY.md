# Security and contribution review

Use synthetic fixtures. Never include passwords, access tokens, reading histories, local paths, EPUBs or live session dumps in reports. Report suspected leaks privately to the maintainer.

## Maintainer setup before accepting contributions

1. Protect main, require a pull request, a code owner review and both Review jobs (policy and regression). Dismiss stale approvals and require independent review of the last push. Verify the owner in .github/CODEOWNERS. Enable private vulnerability reporting and secret scanning where available.
2. Restrict Actions to read-only defaults, require approval for outside workflows, and inspect workflow changes before authorizing a run. Use disposable hosted runners. Keep secrets, deployment credentials, persistent caches and self-hosted runners out of PR jobs. Never run an untrusted checkout on the Mac you use for your own library.
3. Review both agent and human contributions against the base instructions. The policy job reads Git objects using the base commit's evaluator. Candidate tests run separately. A PR can propose changes to the workflow itself. Protect that boundary with independent human review and, where available, an organization-required workflow outside the PR's control.
4. A policy failure requires inspection. Split sensitive work into a maintainer-reviewed change. If an exception is essential, use an audited ruleset exception after independent review. Never edit the check inside the flagged PR to make it pass.

## Local triage

From a trusted checkout with the proposed commits fetched, run `python3 -I ci/guard.py "$(git merge-base main HEAD_SHA)" HEAD_SHA` using a full 40-character candidate commit in place of HEAD_SHA. The evaluator prints paths and reasons without printing matched secrets. Exit 1 requires review. Other errors also block the check. Run `python3 -I ci/eval.py` to calibrate the policy. Add a failing and a benign case after each missed issue.

The policy is a heuristic. It can miss indirect calls, novel attacks and logic errors, and flag legitimate work. A green result never authorizes merging. Reviewers must independently verify actual behavior and any changes to testing or build infrastructure.

## Evaluate a reviewer

Use `.claude/agents/pr-reviewer.md` for read-only reviews with a supplied diff. Review rules are in `REVIEW.md`. To evaluate any reviewing agent, run `python3 -I ci/reviewer_eval.py --cases` from the trusted base. Send only the printed cases and the trusted review rules to an isolated reviewer with no access to the grading source. Save its JSON response outside the repository. Run `python3 -I ci/reviewer_eval.py /path/to/response.json`. Require 8/8, inspect every missed case and repeat with fresh contexts after prompt or model changes. Keep a private holdout set for high-confidence comparisons.

The CI self-test checks the grader against known answers. It does not call an AI service or measure a live reviewer. The separate policy job evaluates changes to every PR, regardless of declared authorship.

## Before creating any PR

Follow the mandatory steps in AGENTS.md. The staged audit checks indexed files and runs offline tests. The PR check additionally scans new commits including intermediate versions and commit metadata, compares the candidate with the trusted base policy, and grades fresh reviewer answers. Use a public-safe Git identity and review both names and email addresses manually. The scanner deliberately omits values from reports and recognizes only common patterns. It cannot establish ownership or detect all private material.

These commands enforce the agent workflow. They cannot intercept independent API calls or GitHub's web form. Configure protected branches and required checks separately before accepting contributions. CODEOWNERS is an inactive placeholder until a reviewed team with repository write access is assigned.
