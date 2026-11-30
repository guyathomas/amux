---
name: challenge
description: Has independent judges with fresh context argue against a diff or a plan, then answers each finding with evidence in a budgeted loop. Asks both Codex and Antigravity; when only one is available it judges alone, and with neither a fresh subagent does. Use when the user asks for a review, a second opinion, or a pre-mortem, and before shipping.
argument-hint: "[PR# | branch | path | plan slug | focus notes]"
---

# Challenge

Whoever wrote the work does not judge it. A judge that has seen none of your reasoning argues against the work; you check every finding yourself and answer with evidence. Agreement is reached, not assumed.

## Scope

- **Diff:** no argument means base to working tree, including untracked files that belong to the change (not build output or caches). A PR number, branch, or path narrows it. Use the same diff command every round.
- **Gate:** a diff reviewed at a gate in a plan's checklist. An item's gate covers the work since the commit recorded for the previous gate, or since the base when there is none or a rebase has rewritten that commit. The intent names the criteria and risks the gate closes, plus any earlier work in the diff, which is context only; later items are out of scope. When an item's code was already in an earlier gate's diff, review it against the base, limited to that item's paths and criteria: an empty diff never passes an item that has code. An item that changes no code passes on its proof, recorded as "no diff" with the current HEAD. The final gate covers the whole diff and every criterion and risk in the plan.
- **Plan:** a slug, which resolves to `$(git rev-parse --path-format=absolute --git-path amux)/{slug}/prd.md`, or a path to a `prd.md`. Give the judge the absolute path. When the tree already holds code for the plan, the brief says the plan is under review and the code is only evidence about it; otherwise the judge reviews the code.

Do not stash, discard, or include unrelated changes. State the intent and what is out of scope in one or two sentences. For a diff, run the repo's checks first and do not send code they fail on.

## The judges

Every challenge, whether of a plan, a gate, or any other diff, asks both Codex and Antigravity in round one. Always fresh context. Each judge gets the brief below and nothing else: never this conversation, your reasoning, or your opinion of the work. Write the filled-in brief to a scratch file outside the repo.

- **Codex**, when `command -v codex` succeeds. Through Bash with a 600000 ms timeout:

  ```
  out=$(mktemp)
  codex exec --skip-git-repo-check -s read-only -C {repo_root} -o "$out" - < {brief_file}
  ```

  Read the answer from the `-o` file. A non-zero exit, a timeout, or an empty answer means Codex is unavailable for this run.
- **Antigravity**, when `command -v agy` succeeds. From `{repo_root}`, with the same Bash timeout:

  ```
  out=$(mktemp)
  agy --mode plan --sandbox --settings '{"toolPermission":"proceed-in-sandbox","enableTerminalSandbox":true}' \
    --print-timeout 9m -p "$(cat {brief_file})" > "$out"
  ```

  Read the answer from `$out`. Keep every flag: without the sandbox settings each command the judge runs is denied and the answer is empty, and without `--mode plan` it may edit. Plan mode asks the judge not to write but does not prevent it, so the working tree must be byte-identical after the run, tracked and untracked content alike, ignored files aside. Record its state before either judge starts and compare once both have finished, since Codex may be reading the same tree. If it changed, the round is void, both answers included: stop and give the user what changed, neither keeping nor reverting it on your own authority. A non-zero exit, a timeout, or an answer with no `VERDICT:` line means Antigravity is unavailable for this run.
- **A fresh subagent** only when neither is available, started with the same brief as its whole prompt. Say in the report that the judge was Claude-only and why.

When both are available, give both the same brief, independently and at the same time. Prefix ids with the judge (C1, A1); the same claim from both is one finding, and the verdict is CHANGES if either says so. With only one available, that one judges alone, and the report names the missing judge and why. Later rounds go to one judge that answered round one, and it keeps the run. A judge that fails is not tried again in that run; when one fails after round one, another that has not failed takes over, the fresh subagent last. Whenever a judge is asked about a finding it did not raise, the ledger states that finding's claim in full.

Brief:

```
Review only. Do not edit, commit, push, or start other reviewers.
Repo: {abs path}  Base: {sha}  Intent: {intent}  Out of scope: {scope}  Checks: {results; none for a plan}
See: {diff command} and git status --short (read untracked files) | {plan path}
Read the surrounding code. Argue against this work with file:line evidence.
Diff: bugs, broken callers, mismatch with intent, tests a constant-returning stub would pass.
  Flag code the intent does not need. Skip style unless it hides a bug.
Plan: assume the recommended approach was built and failed. Write the likely post-mortems
  and test each against the plan's evidence, its kill criteria, and the repo. Name any
  acceptance criterion with no proof and any guessed assumption a step depends on.
  Unless the checklist is out of scope or not written yet, name each item, and the end of the checklist, that
  lacks a written gate calling for review by both Codex and Antigravity (a single item's
  gate is also the final one). Each is a should, implementation.
  "No surviving failure modes" is a valid answer; do not invent one.
Mark each finding implementation or design.
blocker = the intended case is wrong. should = a real bug in normal use, or a test that would pass without the change. nit = the rest.
Reply:
VERDICT: APPROVE or CHANGES
F1 [blocker|should|nit] [implementation|design] file:line claim. Fix: suggestion
```

Do not edit the files under review while a judge runs. A timeout, an error, or no reply is not approval.

## Answering

A finding is a lead until you have checked it against the code or the source. Settle the severity and the implementation-or-design label yourself: another path, a rare case, or a small cost is a nit, and a mechanical fix is not a design decision, whatever label it arrived with.

- **Agree, implementation:** the smallest fix, with one focused test that fails without it.
- **Disagree:** say why, citing `file:line`, a test, or output.
- **Nit or out of scope:** decline in one line and list it as a follow-up.
- **Design** (structure, abstraction, scope, approach): never fixed on your own authority. Before it goes to the user, make the strongest case for the work as it stands. Then give them the finding, its cost, the alternative, and that defense. In a plan, apply only mechanical tightening, which includes adding a missing gate or judge (never downgraded to a nit, and needing no test); anything that changes scope or approach is the user's decision.

Do not agree to end the loop, and do not let the loop grow the change. If the diff grew, cut before the next round.

## Budget

Three rounds. Round one is full. A later round's brief is the round-one brief with the ledger (each id as fixed, disagreed, or declined, with evidence) and what changed since added after the header; it asks the judge to mark each old id resolved or still open and to cover only open ids and changed code. The judge may reopen anything you declined or downgraded; your label does not close it. Stop early when a round returns only nits and reopens nothing. An item still disputed after two exchanges goes to the user with both sides in a few lines each. The budget running out is not approval.

## Report

The judges used, and any that was missing or failed and why; rounds; fixed, declined, and disputed findings with reasons; design decisions waiting on the user; diff size before and after.
