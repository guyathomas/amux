# Changelog

All notable changes to the amux plugin. Versions follow semver: breaking changes to commands, hooks, or artifact formats bump the major version.

## [12.2.0] - 2026-11-30

### Added
- **`challenge` runs its judges in the background and reports their progress** from their logs. It acts on no finding until every judge has finished or been stopped and the state comparison is done.
- **`run-judge.sh` starts each judge and stops a stuck one**: after 10 minutes with no new log output, or 30 minutes overall. It tracks the judge's processes while it runs, including ones it has seen that later detach, and returns only once they are gone (one that detaches and loses its parent within a second can be missed); if it cannot stop one, it exits 126 and the round is void. It prints the longest gap in the log, and leaves no answer from a stopped judge. `scripts/test-run-judge.sh` tests it in CI.

### Changed
- The 9-minute Antigravity limit and the 10-minute Bash limit are replaced by the launcher's, and the brief's time budget goes from about 8 minutes to about 25. A slow judge can now take up to 30 minutes per round.
- Permission rules for `codex exec` and `agy --mode plan` no longer cover `challenge`, which now runs the launcher script.

## [12.1.1] - 2026-11-30

### Fixed
- **The Antigravity judge is less likely to time out without an answer.** Large diffs can still time out, which makes it unavailable for that run, never an approval. Its plan mode could also end with "plan created, please approve" instead of an answer. The shared brief now tells either judge to answer in its final message, skip `node_modules` and build output, and answer within about 8 minutes; Antigravity runs at `--effort medium`.
- **The Antigravity judge was silently unavailable in a linked git worktree.** The sandboxed shell could not reach the git directory, and the run exited 0 with no answer. The command now adds the git common directory with `--add-dir`, and the skill reports `denied_actions` as the reason when a run is denied.
- Both judges stream events to a log. One rule covers both: no `VERDICT:` line, a non-zero exit, or a timeout means unavailable, and partial output is evidence for the user, never a verdict.
- The brief runs git as `git -C {repo}`. In a trial, `--add-dir` started Antigravity's shell in the main repo's git directory, where a bare `git` fails or resolves the wrong `HEAD`.
- A failed `agy` run no longer exits 0 through `jq`, which is now a listed prerequisite for the Antigravity judge.
- `HEAD`, refs, stashes, and the plan file are recorded and compared along with the working tree.

## [12.1.0] - 2026-11-30

### Added
- **Review gates in every plan.** `plan` ends each checklist item in a written gate (its proof, then a Codex and Antigravity challenge of that item's diff) and closes the checklist with a final gate on the whole diff. A single item's gate is also the final one.
- **`challenge` enforces the gates.** When it reviews a plan's checklist, a missing gate or judge is a `should` that the author fixes without asking. The pre-mortem is exempt because the checklist does not exist yet.

### Changed
- **Every challenge asks both Codex and Antigravity in round one**: plans, gates, and any other diff, which used to get one judge. This adds an Antigravity run to each diff challenge when both are installed. When only one is available, it judges alone and the report names the missing one and why; the fresh subagent is used when neither is.
- The working tree is recorded before either judge starts and compared after both finish; a change voids both answers.
- `ship` runs each item's gate before starting the next item, commits the item once the gate passes, and records the commit, judges, and gate status in `prd.md`, so a resume never resets a gate's budget. A gate that stops without agreement goes to the user; before a PR exists, the work stays on its branch. The merge gate requires every gate in the plan to have passed. Plans without gates ship as before.

## [12.0.0] - 2026-11-29

### Added
- **Antigravity as a second judge in `challenge`.** When Codex is missing or fails and `agy` is installed, the judge is `agy -p` in plan mode with the model chosen in `agy` (Gemini 4 Neon, for example); the fresh subagent is now the last fallback. Its plan mode does not enforce read-only, so a run that changes the working tree voids the round and goes to the user.
- **Plans get two judges.** In round one of a plan challenge, Codex and Antigravity both judge the same brief independently when both are installed; later rounds and diffs use one.
- **Antigravity runs `plan`'s independent spike** when Codex is not installed.
- README section on how amux relates to Claude Code's built-in `/ship`, `/steward`, `/code-review`, and plan mode, and where to change models.

### Changed
- A plan challenged while its code is already in the tree tells the judge the plan is under review; in a trial the judge otherwise spent four of five findings on the code.
- A test that would pass without the change is a `should`, not a nit, so a round with only hollow tests no longer ends the loop early.
- A later round's brief is the full round-one brief plus the ledger.
- **The judge that answers round one keeps the run.** A judge that fails is not retried in that run, and a judge asked about a finding it did not raise gets the claim in full.

## [11.1.1] - 2026-11-14

Fixes from the first end-to-end trial of `plan`, `challenge`, and `ship` on a real change.

### Fixed
- **Plan path was relative.** `git rev-parse --git-path amux` prints `.git/amux`; the skills now use `--path-format=absolute` and say to create the directory.
- **The Codex call could not carry a filled-in brief.** The quoted heredoc blocked substitution; the brief is now written to a scratch file and passed on stdin.
- **`ship` had no path when a PR cannot be filed** (no remote, `gh` not authenticated): it stops after the challenge and reports the title and description.
- The pre-mortem runs before the checklist exists, so the judge is told missing proofs are out of scope there.
- A two-engine spike is inconclusive only when the runs disagree on the falsifier.
- `challenge` spells out the brief for later rounds, has the author settle the implementation-or-design label as well as the severity, and leaves build output and caches out of the diff.
- A test that passes before the change counts as proof only after a mutation check.

## [11.1.0] - 2026-11-14

### Changed
- **Plans no longer live in the working tree.** `plan` keeps `prd.md` under `git rev-parse --git-path amux`, so it is never tracked and leaves no dead files. `ship` writes the decision record (the ask, the approach, rejected alternatives and what ruled them out, surviving risks) into the PR description and deletes the plan after merge.
- Spikes run in a scratch directory outside the repo; their question, falsifier, and result are recorded in the plan.
- `retro` reads plans from the git directory while they exist and from the PR description once shipped, and no longer writes `retros/{date}-{slug}.md`: its report is the final message and the approved edits are the record.

### Removed
- Validation rules that guarded against the repo's history instead of a real failure: the 900-word limit per skill, the ban on an `agents/` directory, the blacklist of removed component names, and the README skill count. Contributor conventions are merged down to six.

### Upgrading
- A plan already in `plans/{slug}/` still works: pass the path to its `prd.md` to `/amux:plan`, `/amux:ship`, or `/amux:challenge`. Delete it yourself once shipped.

## [11.0.0] - 2026-11-14

A rebuild around contracts instead of procedures: four skills, no agents. Each skill states what is permitted, what done means, when to stop, and what must go to the user, and leaves the method to the model. Skills, agents, and the plan format changed, hence the major bump.

### Added
- **`ship` skill**: takes a change to a merged PR. It finishes the change (one checklist item at a time when there is a plan), proves it, runs `challenge`, files the PR, watches CI and review, and merges once the merge gate passes. `no-merge` stops when the PR is ready. It never bypasses branch protection, and the user's and project's instructions override its permissions.
- **`challenge` skill**: an independent judge with fresh context argues against a diff or a plan in a loop of at most three rounds. Codex is the judge when installed; otherwise a fresh subagent that receives only the written brief. Findings are leads until checked; a timeout or an exhausted budget is not approval.

### Changed
- **`planning` is now `plan`**, and `plans/{slug}/prd.md` is its only state, written from the first step. The pre-mortem and the plan review both run through `challenge`. The plan ends in a checklist that maps every acceptance criterion and surviving risk to its proof.
- **`retro`** reads `prd.md` deviations, challenge outcomes, and PR threads in place of the removed state files.
- **No pinned models.** Judges run on the session's model, so they are never weaker than the author.
- `scripts/validate.sh` checks manifests, skill names, a 900-word limit per skill, references, and stale references; the agent, model-pin, and shared-Tools checks are gone.

### Removed
- **`build`**: its gate discipline (failing test first, replan when the code refutes the plan) lives in `ship`.
- **`code-review-pipeline`** and the `review` and `verify` agents: replaced by `challenge`. The CONFIRMED / PLAUSIBLE / REFUTED verdicts are gone and the four severity levels become blocker / should / nit; `reviews/{branch}.md` is no longer written.
- **`research`**: out of scope for a coding-flow plugin.
- The `premortem` and `build-plan` agents, `plan.json`, the shared Tools section, and `toolsDegraded`. Skills say which tools they wanted and could not use.

### Upgrading
- `/amux:planning` → `/amux:plan`; `/amux:build {slug}` → `/amux:ship {slug}`; `/amux:code-review-pipeline` → `/amux:challenge`.
- Existing `plans/*/plan.json` files are ignored. A plan in progress resumes from its `prd.md`; add a checklist to it, or re-run `/amux:plan {slug}`.

## [10.0.1] - 2026-11-08

### Changed
- The marketplace is renamed from `amux-dev` to `amux`, so the plugin installs as `amux@amux`. Existing installs: `/plugin marketplace remove amux-dev`, then `/plugin marketplace add guyathomas/amux` and `/plugin install amux@amux`.

### Fixed
- README install commands pointed at `guyathomas/amux-marketplace`, which does not exist.

## [10.0.0] - 2026-11-08

A simplification release with a few additions: five skills and four agents, no commands, hooks, or MCP server. Skills, agents, the plugin manifest, and the `prd.md` format changed shape, hence the major bump.

### Changed
- **planning absorbs spike and plan-review.** Feasibility spikes (pre-stated falsifier, optional independent Codex run, disagreement is inconclusive) are its SPIKE phase; the plan review (reviewer, verifier on critical and high findings, only CONFIRMED mechanical fixes applied) is its REVIEW-PLAN phase. `/amux:planning review {slug}` re-reviews an existing plan.
- **One reviewer agent.** `review` replaces `review-change` and `review-plan`, with a `change` or `plan` mode; same sections and outputs as before, plus acceptance-criteria, click-test, and `toolsDegraded` checks.
- **Codex is called directly.** `verify`, `premortem`, research challengers, and the planning spike run `codex exec` through Bash with the Codex CLI's default model. The model is no longer pinned in the plugin.
- Skill prose trimmed by roughly a third; the `code-review-pipeline` skill's frontmatter name now matches its directory.
- **Judge roles pin Claude Opus 5.5.** `verify`, `premortem`, and `build-plan` use `model: claude-opus-5-5`; `review` inherits the session model. Validation enforces the list.
- `scripts/validate.sh` checks skill names against directories and flags stale references to removed components; the hook, shim, command, and Codex-model checks are gone.

### Added
- **`retro` skill**: an end-of-session retrospective. It proposes CLAUDE.md, project-skill, or amux changes, each backed by a quoted session moment, and applies only the ones the user approves. Writes `retros/{date}-{slug}.md`.
- **Shared Tools section** in every agent and in the planning and research skills, so the plugin no longer depends on the user's CLAUDE.md. It picks tools by job: version-exact docs, library source via shallow clone, GitHub prior art, a search tool, and a JS-rendering scraper, each with a built-in fallback.
- **Tool check and `toolsDegraded`**: planning and research state up front which tool will serve each job and which are missing or not running; every skill says whether Codex is available, and build checks its test runners. Every gap (not installed, not running, quota exhausted, error, timeout) appears in the report under **Tools degraded**.
- **Combined product and tech spec**: planning captures acceptance criteria and non-goals. `prd.md`'s Goal and Selected approach sections become Product and Design, with a Mermaid diagram when the change crosses components. Every acceptance criterion maps to a gate's test.
- **Click tests and axe-core**: UI gates include a browser click test that runs an axe-core scan; serious or critical violations fail it. The plan reviewer and the code reviewer flag UI work that has neither.
- Inferred non-goals and constraints are marked `inferred` and confirmed by the user; they cannot remove committed click tests or axe scans. Pre-mortem results are stored verbatim; every spike candidate is spiked or recorded as a pre-build check with a reason. Tool statuses add `needs-auth` and `denied`.
- Planning research covers library source, analogous open-source code, and comparable products' public docs.

### Upgrading
- Existing `plans/*/prd.md` files with the old Goal / Selected approach headings and no acceptance criteria still build; re-run `/amux:planning review {slug}` to have the reviewer flag missing criteria. Leftover `task-loop.json` files are ignored and can be deleted.

### Removed
- `commands/` (all six): skills are already invocable as `/amux:<name>`.
- Hooks: the session-start banner and the task-loop Stop hook. Long runs resume from `plan.json` or `state.json`; `task-loop.json` is no longer written.
- The `codex` MCP server (`mcp/codex.py`), its smoke test, and `docs/dual-engine.md`.
- Skills `spike` and `plan-review`; agents `review-change` and `review-plan`.

## [9.0.0] - 2026-10-09

A simplification release: the same finding-versus-judging architecture with a third of the machinery. Agent and artifact formats changed, hence the major bump.

### Changed
- **Thirteen agents become five.** `review-change` replaces the three implementation lenses plus the design, tests, and docs reviewers: one pass with six sections that must each be filled. `review-plan` replaces the four plan reviewers. `verify` replaces the three verifiers and takes a batch of findings that share a file or section, so verification cost scales with files, not findings. `premortem` and `build-plan` stay.
- **Codex only argues against things.** Reviewers and researchers no longer call it; the verifier, the pre-mortem, research challengers, and the optional dual-engine spike do. The AGREE / CHALLENGE / COMPLEMENT merge taxonomy, `crossValidated`, `engines` on findings, and self-reported confidence scores are gone; severity plus verification is the gate.
- **Verification is sized to severity.** Critical and high findings are verified by default; `thorough` adds medium; low passes through as PLAUSIBLE. Large diffs fan out by file group with the same prompt instead of by specialty.
- **One state file per plan.** `plans/{slug}/plan.json` holds scope, approaches, evaluation, spikes, review, and build progress; `prd.md` is the plan; `notes/` is free-form. `state.json`, `approaches.json`, `claude-eval.json`, `codex-eval.json`, `merged-eval.json`, `spikes.json`, `plan-review.json`, and `build.json` are no longer written. Research state drops its counters.
- **Agents declare no `tools:` list**, so they inherit the environment's research MCPs; previously the whitelist hid every installed tool from reviewers and verifiers. Skills state evidence standards instead of tool names and honor tool preferences from the user's own instructions. Validation enforces the no-whitelist rule and the new Fable list (`verify`, `premortem`, `build-plan`).
- **build** warns instead of refusing when a plan has not cleared review, and skips the design section of the final review when the plan was reviewed and no gate recorded a deviation.
- **Prompts cut to roughly a third**: the dual-engine standard and tools menu are no longer injected into every teammate prompt; the agent-teams-versus-subagents prose is gone from every skill (dispatch in parallel; the harness decides).
- `planning` EVALUATE is a Claude evaluation plus the pre-mortem; the cooperative Codex evaluation is removed.
- Research challengers are batched per source URL (the citation check is per source), capped at four batches per round; default iterations drop from 5 to 3.

### Added
- **`spike` skill and `/amux:spike`**, split out of planning: a time-boxed experiment with a pre-stated falsification criterion, optionally run independently on Codex (in a `workspace-write` sandbox confined to the spike directory) and Claude, with disagreement recorded as inconclusive.

### Fixed
- **Dual-engine mode was dead on current Codex CLI.** The plugin declared `codex mcp-server` as its `codex` MCP server; Codex deprecated that command in 0.149.1 and removed it in 0.154.0 (on current versions the old declaration launches the interactive TUI with `mcp-server` as the prompt, so the MCP connection hangs instead of failing). The plugin now ships its own server, `mcp/codex.py`: a standard-library Python stdio MCP shim that runs one `codex exec` per call and returns the final message, keeping the tool name and parameters. It accepts `output-schema` and `timeout-seconds`, honours `AMUX_CODEX_BIN` and `AMUX_CODEX_TIMEOUT` (default 900 s), runs parallel calls concurrently, and kills the whole Codex process tree on client cancel or timeout (the npm wrapper spawns the native binary as a child, which a plain kill leaves holding the pipes). `scripts/test-codex-shim.py` is its protocol smoke test; `scripts/validate.sh` runs it. `python3` is now a prerequisite for the second engine and the session-start banner says when it is missing.

### Removed
- Agents `review-implementation`, `review-design`, `review-tests`, `review-docs`, `review-plan-assumptions`, `review-plan-completeness`, `review-plan-structure`, `review-plan-scope`, `verify-finding`, `verify-design-finding`, `verify-plan-finding`.

## [8.0.1] - 2026-09-09

### Changed
- Codex model updated from `gpt-5-codex` to `gpt-6-astra` in `docs/dual-engine.md` and every skill/agent that calls the `codex` MCP tool.

## [8.0.0] - 2026-09-03

### Added
- **Design review** in `code-review-pipeline`: new `review-design` agent (reconstructs and steelmans the design before critiquing; findings carry checkable premises) and `verify-design-finding` verifier (defends the design as implemented, tests each premise). Design findings are never auto-fixed.
- **Adversarial stages in every skill**: planning kill criteria and pre-mortem; research CHALLENGE phase with challenger teammates; plan-review premise checks on judgment findings.
- **SPIKE phase** in planning (optional, between EVALUATE and PRESENT): time-boxed throwaway experiments with a pre-stated falsification criterion, recorded in `plans/{slug}/spikes.json`.
- **`build` skill and `/amux:build` command**: executes a build-ready plan gate by gate under TDD, verifies the plan's guessed assumptions first, replans on contact with reality, and ends with the review pipeline.
- `scripts/validate.sh` and a GitHub Actions workflow that run structural checks (manifests, hooks, agent names and references, Codex model consistency, README counts).
- `docs/dual-engine.md` as the canonical dual-engine standard; `CLAUDE.md` for contributors; this changelog.
- Session-start banner reports agent-teams availability; `code-review-pipeline` and `plan-review` state the agent-teams prerequisite and the subagent fallback.
- `AMUX_SKIP_TASK_LOOP=1` escape hatch for the task-loop hook.

### Changed
- Agents renamed from `core:*` to plain names; skills reference them as `amux:<name>`. Every agent's JSON `agent` identifier now equals its filename.
- Agents use `model: inherit` (the user's default) instead of all pinning Fable. Only the highest-value judgment roles — `verify-finding`, `verify-design-finding`, `verify-plan-finding`, `review-design`, `premortem`, `build-plan` — pin `fable`; validation enforces the list.
- Planning's pre-mortem and BUILD-PLAN phases are now agents (`premortem`, `build-plan`) instead of inline steps, so the pre-mortem attacks the recommendation from fresh context and the gate plan is written by a pinned model.
- `verify-plan-finding` no longer hard-codes a docs MCP; it uses whatever docs tool the environment provides.
- Plan reviewer agents no longer emit `buildReady` (the orchestrator computes it after verification).
- Codex agreement is a display signal everywhere, not a confidence bump.
- Session-start banner softened: skills are invoked explicitly, nothing runs automatically.

### Removed
- **`/review-code` command and `review-code` agent** — folded into `code-review-pipeline`, whose design reviewer handles plan alignment and whose small-diff path covers the standalone case.
- **`review-gate.sh`** (Stop hook forcing a review) and **`post-plan-approval.sh`** (auto-nudging plan-review).
- **`pre-commit-quality-gate.sh`** — the last automatically enforcing hook; the `build` skill runs the plan's quality commands at every gate instead.
- `hooks/run-hook.cmd` (deprecated polyglot wrapper) and the legacy `~/.config/amux/skills` warning.

## [7.6.0] and earlier

See git history.
