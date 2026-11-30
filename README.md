# Amux

Plan, ship, and challenge skills for Claude Code. Each skill states a contract (what is permitted, what done means, when to stop, what must come to you) and leaves the method to the model. Whoever writes the work never judges it: independent judges with fresh context argue against it, and every challenge asks both Codex and Antigravity, two different models, when their CLIs are installed.

## What's Included

### Skills

Invoke as `/amux:<name>` or let Claude pick one when the request matches.

- **plan** — Researches approaches against real sources, states what would rule each one out before recommending any, runs a pre-mortem through `challenge`, spikes open feasibility questions against a pre-stated falsifier, and once you choose writes a checklist mapping every acceptance criterion and surviving risk to the proof that closes it, with a Codex and Antigravity review gate on each item and on the whole diff.
- **ship** — Takes a change from wherever it stands to a merged PR: finishes it (one checklist item at a time when there is a plan, each through its review gate), proves it, has it challenged, files the PR, watches CI and review, and merges when the merge gate passes. `no-merge` stops when the PR is ready. It returns to `plan` when the code refutes the plan.
- **challenge** — Codex and Antigravity independently argue against a diff or a plan. You get a budgeted loop of three rounds in which every finding is checked, then fixed, disputed with evidence, or declined. Design findings always come to you.
- **retro** — End-of-session retrospective: finds where the session lost time or quality and proposes exact changes to your CLAUDE.md files, project skills, or amux, each backed by a quoted moment. Nothing is applied without your approval.

### What it writes

Nothing that goes stale lands in your tree. `plan` keeps each plan inside the git directory (`git rev-parse --git-path amux`), where it is never tracked and survives a context reset. When `ship` files the PR it writes the decision record (the ask, the approach, what was rejected and why, surviving risks) into the description, and deletes the plan after merge. Spikes run in a scratch directory outside the repo. `retro` writes no report; the edits you approve are the record.

## How it stays honest

- **Proof is observed, not asserted.** A fix counts when the reproduction that failed now passes, or a test written first failed on an assertion and now passes. Mocked tests do not prove a UI works.
- **Failure conditions come first.** Approaches carry kill criteria before one is recommended; spikes carry a falsifier before they run.
- **The judges have fresh context.** Each receives a written brief and the work, never the author's reasoning. Their findings are leads until checked, and a timeout or an exhausted budget is not approval.
- **Design is your call.** Only implementation findings are fixed without asking.

## What ship is allowed to do

Invoking `ship` permits branching, committing, pushing the PR's branch (force-pushing it with `--force-with-lease` after a rebase), and merging once the merge gate passes: proof for every change, required checks green, the challenge agreed, review findings settled, and the branch up to date and mergeable. It never uses `--admin` or bypasses branch protection, and never touches production, data, other branches, or anything outside the repo. Your own and your project's instructions override it, so a rule that says to ask before merging still holds. Pass `no-merge` to keep the merge for yourself.

## Codex and Antigravity

Codex argues against things; it never co-authors. `challenge` runs `codex exec` in a read-only sandbox with your Codex CLI's default model, and `plan` can give it an independent spike confined to its own directory (Antigravity runs that spike when Codex is missing). Unless you run in auto mode, allow `Bash(codex exec:*)` in your settings to avoid a prompt for that spike.

Antigravity judges alongside Codex. `challenge` runs `agy -p` headless in plan mode, sandboxed, with the model you chose with `/model` in `agy` (Gemini 4 Neon, for example) at medium effort, streaming its events to a log so a timeout leaves evidence. Plan mode asks the judge not to write but does not enforce it, so `challenge` requires the tree, `HEAD`, refs, stashes, and any plan file to be unchanged once both judges finish and stops to show you anything the judge touched.

`challenge` starts both through `skills/challenge/run-judge.sh`, in the background, and reports progress from their logs. The script stops a judge whose log has no new output for 10 minutes or that has run for 30, and a stopped judge is unavailable, never an approval. It also stops the judge's child processes, but can miss one that detaches and loses its parent within a second. Rules that allow `codex exec` or `agy` directly do not cover the script, so expect a prompt for each judge unless you run in auto mode. Its path includes the plugin version, so a rule for the exact path stops matching after an update.

Every challenge asks both in its first round: plans, the gates in a plan's checklist, and any other diff. A plan has one gate per item, plus a final one on the whole diff before the PR (a single-item plan has just one), and `challenge` reports a plan that leaves a gate out. With only one available, that one judges alone and the report says which was missing and why. Without either the judge is a fresh Claude subagent and the report says so.

## amux and the built-ins

Claude Code ships its own `/ship`, `/steward`, `/code-review`, and plan mode. amux does not depend on them and overlaps only in part:

- **Models.** No skill pins a model; each runs on your session's. The plan lives in the git directory so that a fresh session can pick it up, which makes plan-to-ship the place to change models: plan on your strongest, then start a new session on a cheaper one and run `/amux:ship {slug}`.
- **Merging.** The built-in `/ship` never merges; `amux:ship` does, once its merge gate passes. To merge yourself and use the built-in watch, run `/amux:ship {slug} no-merge` and then type `/steward`.
- **Review.** `/code-review` is a Claude-only review of a diff. `amux:challenge` puts different models against the work, covers plans as well as diffs, and brings design findings to you.

## Prerequisites

- **Claude Code** with plugin support
- **GitHub CLI** (`gh`), authenticated, for `ship`
- **Codex CLI** (optional): `npm i -g @openai/codex`
- **Antigravity CLI** (optional): [install `agy`](https://antigravity.google/docs/install) and sign in once interactively; it also needs `jq`

## Installation

```bash
/plugin marketplace add guyathomas/amux
/plugin install amux@amux
```

## Validation

`bash scripts/test-run-judge.sh` tests the judge launcher with fake CLIs (it needs `jq` and `perl`). `bash scripts/validate.sh` checks that the manifests parse and agree on a version the CHANGELOG has, that each skill's name matches its directory, and that every `amux:<name>` reference resolves. CI runs both on every push and pull request.

## License

MIT — see [LICENSE](LICENSE)
