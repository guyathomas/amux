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

Start each judge through the launcher, as its own Bash call with `run_in_background` and a 2100000 ms timeout (longer than the launcher's own limit, which must be the one that ends the run). Make `out` and `log` with `mktemp` first, one pair per judge:

```
bash "${CLAUDE_SKILL_DIR}/run-judge.sh" {codex|agy} {repo_root} {brief_file} {out} {log}
```

The launcher holds each judge's command and flags. It stops a judge whose log has no new output for 10 minutes (exit 125) or that has run for 30 minutes (exit 124), and returns only once every judge process it saw is gone (it can miss one that detaches and loses its parent within a second). Exit 126 means some could not be stopped and may still write, so the round is void: give the user the pids it printed. Leave stopping to it: `TaskStop` may leave a judge running. The answer is in `out`, which is empty unless the judge exited 0; `log` is the event stream, written as it happens.

While they run, watch the logs, with the Monitor tool where there is one, and tell the user what each judge is doing. A launcher's exit wakes you, and the challenge is not over until every launcher has returned. Progress is not a result: do not act on, answer, or report any finding until every judge has finished or been stopped and the state comparison below is done.

- **Codex**, when `command -v codex` succeeds, in a read-only sandbox.
- **Antigravity**, when `command -v agy` and `command -v jq` both succeed, in plan mode and sandboxed.

  `--add-dir` is needed in a linked worktree (and harmless elsewhere): the git directory, which holds the objects and the plan, is outside the working directory, and without it a sandboxed `git` fails, escalates to an unsandboxed command, is denied, and the run exits 0 with no answer. In a trial it made that directory readable only. It can also start the judge's shell in that directory, where a bare `git` fails or resolves another checkout's `HEAD`, so every git command in the brief uses `git -C {repo_root}`. Keep every flag in the launcher: without the sandbox settings each command the judge runs is denied and the answer is empty, and without `--mode plan` it may edit. Plan mode asks the judge not to write but does not prevent it, so the working tree must be byte-identical after the run, tracked and untracked content alike, ignored files aside. Record its state, `HEAD`, `git for-each-ref`, `git stash list`, and the plan file if there is one before either judge starts and compare once both launchers have returned, since Codex may be reading the same tree. If any of them changed, the round is void, both answers included: stop and give the user what changed, neither keeping nor reverting it on your own authority.
- **A fresh subagent** only when neither is available, started with the same brief as its whole prompt. Say in the report that the judge was Claude-only and why.

For Codex and Antigravity alike, an answer with no `VERDICT:` line, a non-zero exit, or a judge the launcher stopped means that judge is unavailable for this run; the report says which limit stopped it. Whatever the run printed to `log` before it stopped (for Codex the `agent_message` items, for Antigravity the `.result.response` of the last event) is evidence to show the user, never a verdict. When Antigravity answered nothing, read `.result.denied_actions` and `.result.error` in `log` and say why: a denied permission is a setup problem the user can fix, not a timeout. The brief's time budget is shorter than the 30-minute limit to give a judge the chance to answer before it is stopped, but it is not enforced: on a large diff a judge can still run out of time.

When both are available, give both the same brief, independently and at the same time. Prefix ids with the judge (C1, A1); the same claim from both is one finding, and the verdict is CHANGES if either says so. With only one available, that one judges alone, and the report names the missing judge and why. Later rounds go to one judge that answered round one, and it keeps the run. A judge that fails is not tried again in that run; when one fails after round one, another that has not failed takes over, the fresh subagent last. Whenever a judge is asked about a finding it did not raise, the ledger states that finding's claim in full.

Brief:

```
Review only. Do not edit, commit, push, or start other reviewers.
Repo: {abs path}  Base: {sha}  Intent: {intent}  Out of scope: {scope}  Checks: {results; none for a plan}
See: {diff command, as git -C {abs path} diff ...} and git -C {abs path} status --short (read untracked files) | {plan path}
Run every git command as git -C {abs path}; your shell may start elsewhere.
Read the surrounding code, not node_modules or build output. Argue against this work with file:line evidence.
Answer in your final message; do not create plan or artifact files. You have about 25 minutes:
  when time is short, answer with what you have and say what you did not check.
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
