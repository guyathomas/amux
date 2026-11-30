# amux — contributor notes

A Claude Code plugin: four skills. There is no build step; the files are the product.

## Layout

- `skills/<name>/SKILL.md` — one skill and its `/amux:<name>` entry point (frontmatter `name` equals the directory). Skills reference each other as `amux:<name>`.
- `skills/challenge/run-judge.sh` — starts a judge and enforces its time limits; `scripts/test-run-judge.sh` tests it with fake CLIs, in CI too.
- `scripts/validate.sh` — structural checks; CI runs it on every push.

A skill that needs fresh context starts a subagent with an inline brief.

## Conventions

- **A skill is a contract, not a procedure.** Write what the model cannot infer: what is permitted, what done means, when to stop, and what must go to the user. Do not tell it how to think, how to parse output, or which order to read files in.
- **Whoever writes the work does not judge it.** The judge always has fresh context and gets a written brief, never the author's reasoning. Every challenge (a plan, a gate, or any other diff) asks both Codex and Antigravity in round one because they are different models: `codex exec` through Bash with the CLI's default model, and `agy -p` with the user's chosen model. Later rounds use one. When only one is available it judges alone and the report names the missing one and why. Both argue against work and never co-author it. `plan` writes the gates, `challenge` raises a missing one as a finding, and `ship` runs them. With neither, the judge is a fresh subagent, and the report says which ran. A judge's finding is a lead until the author has checked it. Nothing pins a model: a pinned judge can be weaker than the author.
- **Design findings are the user's decision** at any verdict; only implementation findings are fixed without asking.
- **Failure conditions are stated before the work:** kill criteria on approaches, falsified-if on spikes, a failing test before the fix.
- **Nothing that goes stale is written to the user's tree.** A plan is one `prd.md` under `git rev-parse --git-path amux`, written from the first step so a context reset can resume, and deleted on merge; the lasting record of a decision is the PR description.
- **The plugin works without the user's CLAUDE.md and without any Claude Code built-in skill or command,** since installs differ. The user's own instructions override any skill, including `ship`'s permissions.

## Before committing

```
bash scripts/validate.sh
bash scripts/test-run-judge.sh
```

Bump `version` in both `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json`, and add a `## [x.y.z]` entry to `CHANGELOG.md`. Removing or renaming a skill or artifact format is a major bump.
