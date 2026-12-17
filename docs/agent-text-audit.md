# Agent text audit

Audit of every structured agent-facing text in `ai/` (global prompt, agents, commands, skills). Each item names a prose rule, where it lives, and a candidate executable replacement: a script, hook, linter rule, config, or test. The candidates are starting points for research, not decisions.

How to use this doc:

- Work one section at a time. Each section stands alone.
- Tick an item once you have decided on it, and note the decision under it.
- "Research" lines list what to confirm before building. Anything marked "unverified" is a claim from the audit that nobody has tested yet.
- "Stays prose" lists rules that need judgment. Shorten them once the mechanical rules move out, but do not try to encode them.

Paths are relative to the repo root. Line numbers are from commit `a0137a0`.

## Contents

1. Cross-cutting: bugs found
2. Cross-cutting: Claude and opencode duplication
3. Cross-cutting: test suite for the agent text
4. Global prompt (`CLAUDE.md`, `AGENTS.md`)
5. Shared review plumbing (scope, read-only, report validation)
6. Agent: code-reviewer
7. Agent: comment-auditor
8. Agent: edge-case-hunter
9. Agent: merge-risk
10. Agent: test-engineer
11. Agent: spec-writer and command `/spec`
12. Command: `/verify`
13. Command: `/review`
14. Command: `/no-comments`
15. Skill: actions
16. Skill: gh-pr
17. Skill: grill-me
18. Skill: mise
19. Skill: ponytail
20. Skill: tofu-dev
21. Skill: unslop
22. Infrastructure to host the checks

---

## 1. Cross-cutting: bugs found

These are defects in the current text, independent of any replacement work.

- [ ] **tofu-dev contradicts its own template.** `ai/.claude/skills/tofu-dev/SKILL.md:95` says a child module must not have a `required_version` block. `assets/module-template/versions.tf` has one, and `references/conventions.md:33-38` requires one in every module. One of the three is wrong.
- [ ] **The tofu tags rule does not exist.** `references/conventions.md:14` lists a `.tflint.hcl` in the layout, and line 111 says tflint enforces `aws_resource_missing_tags`. No `.tflint.hcl` ships in `assets/module-template/`, so `validate-tofu.sh` runs tflint without the tags rule.
- [ ] **`/verify` accepts a PR ref it cannot read.** `ai/.claude/commands/verify.md:4` has no `gh pr diff` or `gh pr view` in `allowed-tools`, while the argument hint offers `PR`.
- [ ] **`/review` requires a checkout it cannot run.** `ai/.claude/commands/review.md:15` says the PR head must be checked out locally. `allowed-tools` has no `gh pr checkout` or `git checkout`.
- [ ] **Reviewer read-only is prose only in Claude.** All five reviewer agents say "read-only, Bash for reading only", but `tools: Read, Grep, Glob, Bash` grants a full shell. The memory note "agent tools: scoped Bash is not enforced" confirms this. The opencode copies enforce it with `permissions`.
- [ ] **mise gate misses three skill rules.** `ai/.claude/skills/mise/scripts/validate-mise.sh` does not check for `latest` or `*` pins, nested `mise.toml` files, or leftover `.tool-versions`, all of which `SKILL.md` forbids.
- [ ] **Redundant global rule.** "Rebase on pull" in `ai/.claude/CLAUDE.md` is already `pull.rebase = true` in `git/.gitconfig:19`.
- [ ] **`AGENTS.md` has drifted from `CLAUDE.md`.** `AGENTS.md` has two extra lines ("Terse, answer-first", "Never claim success you did not observe") and "Push and PR need an explicit ask", and lacks the `/spec` line. Decide whether the difference is deliberate.

Research:

- Whether command `allowed-tools` restricts tools or only pre-approves them. If it only pre-approves, "`/verify` is read-only" is also prose-only. Unverified.

---

## 2. Cross-cutting: Claude and opencode duplication

Current state:

- `actions`, `gh-pr`, `mise`, `tofu-dev`, `unslop` are byte-identical under `ai/.claude/skills/` and `ai/.config/opencode/skills/`, tracked twice.
- `grill-me` and `ponytail` differ only in tool names (`AskUserQuestion` -> `question`, sub-agent -> `subagent` tool) and the `/ponytail` switch line.
- Agents differ in frontmatter (`tools`/`model`/`effort` vs `mode`/`model`/`permissions`) plus a few lines.
- Commands differ in frontmatter and tool vocabulary (`Task call with subagent_type:` -> `subagent tool with agent:`, "single message" -> "single step", `~/.claude/` -> `~/.config/opencode/`).
- `spec-writer` and `/spec` exist only on the Claude side.

Candidates:

- [ ] Symlink the identical skills from the opencode tree to the Claude tree. Research: does stow handle a symlink inside a package, and does opencode follow it?
- [ ] A generator script (`gen-opencode.sh`) that builds the opencode tree from the Claude tree. It would use a per-file frontmatter map and a substitution table for tool vocabulary.
- [ ] A parity test that runs the generator and fails on `git diff`.
- [ ] Decide whether `spec-writer` and `/spec` should exist for opencode.

Research:

- Whether opencode reads `SKILL.md` frontmatter keys it does not know (`argument-hint`, `license`) without error.
- Whether opencode agent `permissions` support command-pattern denies for `shell`, so the generator can emit the read-only rules.

---

## 3. Cross-cutting: test suite for the agent text

None of these exist yet. Each one keeps the prose consistent with itself.

- [ ] **Frontmatter schema.** `name` matches the folder, `description` is under the length limit, `tools` holds valid tool names, `model` is valid. Research: whether skill-authoring's `quick_validate.py` covers agents and commands too, or only skills.
- [ ] **Agent references.** Every agent name a command or agent mentions (`code-reviewer`, `comment-auditor`, and so on) has a file in `agents/`.
- [ ] **Path references.** Every `references/*.md`, `scripts/*` and `assets/*` path a `SKILL.md` mentions exists.
- [ ] **unslop rule ids.** Ids are unique and ascending. Every "rule N" cited elsewhere exists. `SKILL.md` says ids are stable and other skills cite them, so a test should protect that.
- [ ] **Shell scripts.** `shellcheck` on every `*.sh` under `ai/` (skill scripts, `statusline.sh`).
- [ ] **Trigger evals.** `evals/triggers.json` already exists for five skills. Run skill-authoring's `run_eval.py` as an on-demand task, not in every CI run, because each run costs model tokens.
- [ ] **Linter fixtures.** Every new linter from the sections below gets a good and a bad fixture plus a test that asserts pass and fail. Research: bats-core vs plain shell asserts.

---

## 4. Global prompt (`CLAUDE.md`, `AGENTS.md`)

Files: `ai/.claude/CLAUDE.md`, `ai/.config/opencode/AGENTS.md`.

Candidates:

- [ ] **"Never commit on main, master, or develop."**
  - Option A: a Claude `PreToolUse` hook on Bash that matches `git commit` and blocks when the current branch is protected.
  - Option B: a global git `pre-commit` hook via `core.hooksPath`. This also applies to you, and you commit on main in this repo, so it would need an opt-out such as `git config hooks.allowMain true`.
  - Research: hook input shape for Bash (`tool_input.command`), exit code 2 semantics.
- [ ] **"Subjects: feat:/fix:/chore:/refactor: + lowercase present-tense subject."**
  - A global `commit-msg` hook with a regex like `^(feat|fix|chore|refactor)(\([a-z0-9,-]+\))?: [a-z]`.
  - "Present tense" is not checkable by regex. A small denylist of past-tense first words (`added`, `fixed`, `updated`) catches the common case.
  - Research: commitlint vs a plain regex. commitlint needs node, which mise already provides.
- [ ] **"`--force-with-lease`, never `--force`."**
  - A `PreToolUse` hook with a regex. A permission deny on `Bash(git push --force:*)` would also block `--force-with-lease`, because permission rules match by prefix.
  - Research: whether permission rules support anything beyond prefix and glob matching.
- [ ] **"Rebase on pull."** Already enforced by `git/.gitconfig:19`. Delete the line.
- [ ] **"Ask before push, PR, deploy."**
  - `permissions.ask` entries in `ai/.claude/settings.json`: `Bash(git push:*)`, `Bash(gh pr create:*)`, `Bash(gh pr ready:*)`, plus the T3 PR tools.
  - Research: how `ask` interacts with `defaultMode: auto` and `skipAutoPermissionPrompt: true`.
- [ ] **"Ask before deleting."** `deny: Bash(rm *)` already exists. Consider whether `git clean`, `git reset --hard` and `find -delete` need the same.
- [ ] **"ASCII only: `-` for dashes, `->` for arrows."**
  - A `check-ascii` script that flags em and en dashes, curly quotes, and unicode arrows. Run it from a `PostToolUse` hook on Edit/Write for `*.md`, and from `commit-msg`.
  - Scope it to prose files. Code can contain unicode on purpose.
- [ ] **"Format and lint the touched files."**
  - A `PostToolUse` hook on Edit/Write that runs the formatter for the file extension, or `mise run fmt` when the repo defines it.
  - Research: hook latency on large repos, and how to find the project's formatter without a long lookup table.
- [ ] **"Run tests and build ... repeat until green."**
  - A `Stop` hook that runs `mise run check` (or a detected test command) and blocks the stop with the output when it fails.
  - Research: `Stop` hook loop protection (`stop_hook_active`), and running only when files changed during the turn.
- [ ] **"New logic ships with tests."**
  - A weak heuristic only. A `Stop` hook or CI step could warn when the diff touches source files but no test files.
  - Decide whether a noisy warning is worth having.
- [ ] **"Load the unslop skill before writing docs, READMEs, PR and commit bodies."** Replaced in part by the unslop linter (section 21) running from the same hooks.

Stays prose: push back, stop after two failed attempts, fix adjacent issues, no time estimates, suggest `/spec`, the `/no-comments` and `/verify` steps of the work loop.

---

## 5. Shared review plumbing

These rules repeat across all five reviewer agents and three commands. Solve them once.

### 5a. Scope resolution

Repeated in: every reviewer agent ("If no scope is given, use the current branch against the repo's default branch, plus the uncommitted working tree"), `verify.md:13-18`, `no-comments.md:11-17`, and `review.md` by reference.

- [ ] A `scope.sh [target]` script that accepts a path, a commit range, a branch, or a PR ref. It prints the changed files and the exact diff commands.
  - It resolves the default branch (`git symbolic-ref --short refs/remotes/origin/HEAD`, falling back to `main`).
  - It handles PR refs, which fixes the `/verify` and `/review` bugs in section 1.
  - Research: whether to check out the PR head or use `gh pr diff` plus `git fetch origin pull/N/head` without a checkout, so the line numbers still match.

### 5b. Read-only enforcement

Repeated in: code-reviewer rule 1, comment-auditor rule 1, edge-case-hunter rule 1, merge-risk rule 1, test-engineer rule 1.

- [ ] A `PreToolUse` hook in each agent's frontmatter (`hooks:`) that denies shell commands which write:
  - redirects `>` and `>>`
  - `tee`, `sed -i`, `perl -i`, `rm`, `mv`, `cp`
  - git commands that write (`commit`, `push`, `checkout`, `reset`, `stash`, `apply`, `restore`)
  - formatters in write mode
- test-engineer needs to run test suites, which write caches. So this has to be a denylist, not an allowlist.
- Research: confirm that agent frontmatter supports `hooks:` in your Claude Code version and that the hooks apply only while that agent runs. Unverified.
- Research: whether the opencode `permissions` in the opencode agents can serve as the source of truth for the same denylist.

### 5c. Report validation

Repeated in: every reviewer's output template, "every finding names a real `file:line` inside the scope, invent nothing", and the verdict rule (any Critical or Important means `REQUEST CHANGES`).

- [ ] A `SubagentStop` hook (or a check inside the workflow in section 12) that:
  - parses the report,
  - checks every cited `file:line` against the diff hunks from `scope.sh`,
  - checks that the verdict matches the findings,
  - checks that the required sections are present,
  - exits with code 2 and feedback so the agent fixes its report.
- [ ] Alternative: have each agent return JSON that matches a schema, and validate the schema instead of parsing markdown. See section 12.

---

## 6. Agent: code-reviewer

File: `ai/.claude/agents/code-reviewer.md`.

Candidates:

- [ ] Read-only (rule 1) -> section 5b.
- [ ] Scope (lines 16-20) -> section 5a.
- [ ] Verdict rule (rule 4) and output template -> section 5c.
- [ ] "Performance: N+1 queries, unbounded loops or fetches" -> mostly judgment. Where an ORM is in use, per-repo lint plugins exist. Research per stack.
- [ ] "Security: secrets, injection, vulnerable new dependencies" -> `gitleaks` or `trivy fs --scanners secret,vuln` on the diff, run before the agent and passed to it as input. Then the agent judges findings instead of hunting for them.

Stays prose: the five dimensions, severity definitions, "read tests and specs before the code", "when uncertain, say so".

Note: rule 6 ("for a nit, suggest a lint or formatter rule") already points in the direction of this audit.

---

## 7. Agent: comment-auditor

File: `ai/.claude/agents/comment-auditor.md`.

Candidates:

- [ ] Read-only (rule 1) -> section 5b.
- [ ] Verdict rule (rule 3) and template -> section 5c.
- [ ] **MUST KILL categories that a linter can detect.** Build a per-repo lint baseline that the auditor's findings can point to.
  - Commented-out code: ruff `ERA001` (eradicate). Research the JS, TS and Go equivalents.
  - TODO and FIXME without an issue link: ruff `TD003`, ruff `FIX001-004`, eslint `no-warning-comments`, golangci `godox`.
  - Banners and section dividers: a regex check for lines of repeated `=`, `-`, `#` or `*` inside comments.
- [ ] **Suppressions.**
  - eslint: `eslint-comments/no-unlimited-disable`, `eslint-comments/require-description`, `eslint-comments/no-unused-disable`.
  - TypeScript: `@typescript-eslint/ban-ts-comment` (ban `@ts-ignore`, require a description on `@ts-expect-error`).
  - Python: ruff `PGH003` (blanket `type: ignore`), `PGH004` (blanket `noqa`), `RUF100` (unused `noqa`).
  - Go: golangci `nolintlint` with `require-specific` and `require-explanation`.
  - Rust: clippy `allow_attributes_without_reason`.
- [ ] **A language-agnostic pre-filter.** A `diff-comments.sh` that extracts only the added comment lines from the diff, tagged by the heuristics above. The auditor then gets a short list to judge instead of the whole diff.
  - Research: comment syntax detection per extension, or tree-sitter queries for accuracy.

Stays prose: the keep list, the evidence hunt (`git log -S`, `git blame`), refactor targets, review mode.

Open question: should the lint baseline live in this repo as a template that skills copy into projects, or in each project only?

---

## 8. Agent: edge-case-hunter

File: `ai/.claude/agents/edge-case-hunter.md`.

Candidates:

- [ ] Read-only (rule 1) -> section 5b.
- [ ] Verdict, template, "every finding names a real file:line" (rule 2) -> section 5c.
- [ ] **Call sites: argument count, order, types, defaults** (Step 1). A type checker does this exactly: `tsc --noEmit`, pyright strict, mypy strict, `go vet`. Run it before the agent and pass the output in.
- [ ] **Implicit enum branches** (Step 1). Exhaustiveness linters: `@typescript-eslint/switch-exhaustiveness-check`, Go `exhaustive`, Rust's compiler, Python `assert_never` with pyright.
- [ ] **Swallowed errors** (Step 2, Failure). Go `errcheck`, eslint `no-empty` plus `@typescript-eslint/no-floating-promises`, ruff `BLE001`, `S110`.
- [ ] **Step 5, "grep the test files for a case that exercises it."** Coverage reports answer "is this line or branch exercised" better than grep. Research: branch-coverage diff tools such as `diff-cover`.

Stays prose: the trace method, the reachability gate, the deletion check, severity and confidence.

---

## 9. Agent: merge-risk

File: `ai/.claude/agents/merge-risk.md`.

Candidates:

- [ ] Read-only (rule 1) -> section 5b.
- [ ] **Scoring (lines 54-63) and verdict (lines 64-68).** This is arithmetic the model is told to do in its head. Replace it with a script.
  - The agent returns the five verdicts and the gaps as JSON.
  - `score.js` or `score.sh` computes the weighted score, the risk level, the gate result and the severity of each gap.
  - Delete the Scoring, Verdict and Output Format prose.
- [ ] **"Sensitive areas carry outsized risk ... name each one touched"** (Impact).
  - A `risk-paths.yml` with globs for auth, permissions, payments, migrations, lockfiles and dependency manifests, infra and config.
  - A script classifies the diff against it and passes the result to the agent.
  - Research: per-repo overrides, CODEOWNERS-style syntax.
- [ ] **"Dependency bumps."** Detect a lockfile or manifest change in the diff by script.
- [ ] **"Missing proof (screenshot, recording, profile)."** Judgment, but a PR-body check for attached images could feed it when the scope is a PR.

Stays prose: the five category definitions and what counts as a gap in each.

---

## 10. Agent: test-engineer

File: `ai/.claude/agents/test-engineer.md`.

Candidates:

- [ ] Read-only (rule 1) -> section 5b, as a denylist because it must run suites.
- [ ] **"Auto-detect the runner and build from the repo."** A `detect-check-cmd.sh` that tries mise tasks, `package.json` scripts, `Makefile`, `go.mod`, `pyproject.toml`, in that order, and prints the command.
- [ ] **"~80% line coverage as a floor, ~95% on critical paths."** Coverage thresholds in the project config: jest or vitest `coverageThreshold`, `pytest --cov-fail-under`, Go `-coverprofile` plus a threshold script. Then the suite itself fails.
- [ ] **"Flag tautological, assertion-free, or always-green tests."**
  - jest or vitest: `expect-expect`, `no-conditional-expect`, `valid-expect`.
  - Python: ruff `PT` rules (flake8-pytest-style).
- [ ] **"Flaky patterns (wall-clock sleeps, live network, ordering dependence)."**
  - eslint `no-restricted-syntax` against `setTimeout` or `sleep` in test files.
  - jest `no-focused-tests`, `no-disabled-tests`.
  - Go `tparallel`, `paralleltest`, `thelper`.
  - Research: network-blocking test runners (`pytest-socket`, msw strict mode).
- [ ] **"Mocks only at system boundaries."** Hard to lint in general. Research: eslint `no-restricted-imports` against mocking internal modules (`jest.mock('../...')`).
- [ ] Verdict and template -> section 5c.

Stays prose: smoke-test choice, test level, behavior vs implementation, honoring repo testing rules.

---

## 11. Agent: spec-writer and command `/spec`

Files: `ai/.claude/agents/spec-writer.md`, `ai/.claude/commands/spec.md`.

Candidates:

- [ ] **Filename rule** (spec-writer section 4): `<date>-<slug>.md`, kebab-case, 2-4 words, at most 40 characters, `-2` suffix on collision. A `spec-new.sh <slug>` creates the file from the template and handles the suffix.
- [ ] **"Keep the raw prompt verbatim"** (spec-writer rule 1, `/spec` rule 2). Let the script write the `## Raw prompt` block from the argument, so the model never retypes it.
  - Research: quoting `$ARGUMENTS` safely into a shell command, or using `!` command execution in the command body.
- [ ] **Decisions YAML** (spec-writer section 5): header at most 12 characters, 2-4 options, first option ends with "(Recommended)", `depends_on` references valid ids, no cycles. A JSON Schema plus a small validator for the cycle check.
- [ ] **Ticket frontmatter**: `status` in `draft|clarified|planned|done`, dates in `YYYY-MM-DD`. The same validator.
- [ ] **List mode** (`/spec` section 1, Empty): glob, read frontmatter, sort by status, print a table. A `spec-ls.sh`.
- [ ] **"Write only inside `specs_dir`"** (spec-writer rule 2). A frontmatter `PreToolUse` hook on Write that denies paths outside `.claude/specs/`.

Stays prose: triage, the ambiguity scan, facts vs decisions vs assumptions, the interview loop.

---

## 12. Command: `/verify`

File: `ai/.claude/commands/verify.md`.

Candidates:

- [ ] **Scope** (section 1) -> section 5a.
- [ ] **Fan-out** (section 2): "all five in a single message", "identical scope descriptor", "pass no `model` parameter".
  - Option A: a saved workflow `.claude/workflows/verify.js` that calls `parallel()` with five `agent()` calls, each with a `schema`. The command body becomes "run the verify workflow with `$ARGUMENTS`". Running a saved workflow from a slash command counts as opt-in under the Workflow tool rules.
  - Option B: keep the prose fan-out and validate only the merge output.
  - Research: the workflow-authoring skill for the script API and per-agent `schema` support. There is no opencode equivalent, so opencode keeps the prose version.
- [ ] **Merge** (section 3) is deterministic:
  - Verdict OR: any `REQUEST CHANGES` wins.
  - Severity map: `Correctness` -> Critical, `MUST KILL` -> Important, `Nit` -> Nit.
  - Dedupe by `file:line`, list every agent that flagged it, `[all]` when all five did.
  - Never downgrade.
  - Handled-but-untested items join Coverage Gaps, deduped against test-engineer gaps.
  - Put this in JS inside the workflow, or in a standalone `merge-findings` script over JSON.
- [ ] **Output template** (lines 54-93). Render it from the merged JSON.
- [ ] **"`/verify` is read-only"** (rule 4). If `allowed-tools` only pre-approves (see section 1), add a frontmatter hook or convert the command into a skill with hooks.

Stays prose: almost nothing, once the workflow exists. Each agent's prompt line stays.

---

## 13. Command: `/review`

File: `ai/.claude/commands/review.md`.

Candidates:

- [ ] **Scope and fan-out** -> sections 5a and 12, with the comment-auditor prompt in review mode.
- [ ] **Merge rules** (section 3) -> the same merge code as section 12, plus the `/review`-specific filters (merge-risk Nits that map to a concrete ask, edge-case-hunter Declined to judge dropped).
  - "Nits that map to a concrete ask" is judgment. Decide whether the agent tags it or the merge drops all merge-risk Nits.
- [ ] **Summary line** (section 4): a fixed lookup from the merged severities and agent failures. Script.
- [ ] **Table format**:
  - `sev` order critical, important, nit; within a severity `pr` rows first, then by file; within a file, empty line, then new-side lines ascending, then `old` lines.
  - `line` is the number alone, `old 42` for deletions, empty for `pr`.
  - Render all of this from JSON.
- [ ] **Comment cell rules**: no `|`, no newlines, all lowercase except paths and backticked code, ASCII only, under 25 words, a full question ending in `?`. Validate each cell by script and send failures back to the model.
- [ ] **"If any agent returned REQUEST CHANGES but no Critical or Important row survived"** -> an assertion in the merge script.

Stays prose: the voice rules for wording (friendly, "can we", plain words), the example.

---

## 14. Command: `/no-comments`

File: `ai/.claude/commands/no-comments.md`.

Candidates:

- [ ] **Scope** (section 1) -> section 5a.
- [ ] **Step 5, verify** -> the same `check` command as the global work loop (section 4).
- [ ] **"Never commit"** (rule 5). A `PreToolUse` deny on `git commit` while the command runs. Research: commands may not support `hooks:` in frontmatter; skills do. Converting `/no-comments` to a skill may be needed.
- [ ] **"Never rewrite a comment into a shorter comment"** (rule 3). Checkable after the fact: a changed comment line (not deleted, not untouched) in the post-run diff is a violation. Script over `git diff`.
- [ ] **"Never widen the fence"** (rule 2). Checkable: every hunk in the post-run diff falls inside the original scope's files. Script.

Stays prose: triage of the auditor's findings, choosing the refactor, encoding constraints.

---

## 15. Skill: actions

Files: `ai/.claude/skills/actions/SKILL.md`, `scripts/lint-actions.sh`, `assets/zizmor.yml`, `assets/pinact.yaml`.

Status: done. The skill now runs one gate, `scripts/lint-actions.sh [--fix] [dir]`, and keeps only the rules that need judgment.

Research result, measured with zizmor 1.33.1, pinact 5.0.2 and actionlint 1.7.12 on a fixture that breaks every rule:

| Rule | actionlint | zizmor `--pedantic` | pinact |
|---|---|---|---|
| SHA pin, `actions/*` included | no | `unpinned-uses` | `run --check` |
| `# vX.Y.Z` matches the SHA | no | `ref-version-mismatch` (needs a token) | `--verify-comment` |
| Write the pin and the comment | no | no | `run`, `run -u` |
| Least-privilege `permissions` | no | `excessive-permissions` | no |
| `persist-credentials: false` | no | `artipacked` | no |
| `run-name` contexts | yes | no | no |
| `name` on workflow and job | no | `anonymous-definition` | no |
| `concurrency` block present | no | `concurrency-limits` | no |
| Syntax, expression types, shellcheck | yes | no | no |

- [x] **Is zizmor plus pinact enough?** No. Only actionlint checks `run-name` context availability, YAML and expression errors, and inline scripts. All three are needed.
- [x] **Role of each tool.** actionlint and zizmor are the checkers. pinact is the fixer: zizmor already detects everything `pinact run --check` detects, so the gate calls pinact only under `--fix` (pin) and `--update` (bump).
- [x] **One tool for all three.** No single binary bundles them. super-linter and MegaLinter do, as Docker images. The gate is a wrapper script, the same pattern as `validate-mise.sh`.
- [x] **Config.** The gate uses the project's `zizmor.yml` or `.pinact.yaml` when present and the skill's `assets/` copies otherwise. actionlint has no rule settings, so no config ships for it.
- [x] **Global binaries.** `actionlint`, `pinact`, `shellcheck` and `zizmor` are in `mise/.config/mise/config.toml`. actionlint and shellcheck were shims with no global version before, so they did not run outside a project that pinned them.
- [x] **zizmor extras adopted.** Template injection, `impostor-commit` and `stale-action-refs` all run as part of `--pedantic`.
- [x] **New policy.** `assets/pinact.yaml` sets a 7-day minimum release age. It applies only to `--update`, which is why bumps go through the gate.
- [x] **Eval on a scratch monorepo** (two runs by a fresh agent). Two zizmor audits conflicted with the skill and are disabled in `assets/zizmor.yml`:
  - `self-repository` asks for `uses: $/...`, which actionlint 1.7.12 rejects, so the gate could not pass.
  - `undocumented-permissions` asks for a comment on each permission, which breaks the no-comments rule.
- [x] **Eval found an unquoted `run-name`.** ` #` starts a YAML comment, so `run-name: CI for PR #${{ ... }}` became `CI for PR`. No linter caught it. The skill now says to quote `run-name`.

Still prose, because no tool checks them:

- [ ] `name` on every step.
- [ ] `run-name` present.
- [ ] Deploys set `cancel-in-progress: false`. zizmor accepts either value.
- [ ] No single-step composite action.
- [ ] No comments except `# vX.Y.Z`.
- Candidate: yq checks appended to `lint-actions.sh`. yq has no global mise version today.

Stays prose: tooling research, file splitting by domain and cadence, composite vs reusable workflow choice, cache key patterns, the speed tradeoff of `setup-*` actions.

---

## 16. Skill: gh-pr

File: `ai/.claude/skills/gh-pr/SKILL.md`.

Candidates:

- [ ] **Step 1, branch and draft.** A `pr-open.sh <type>/<slug>` that finds the base, fetches, branches, optionally makes the empty commit, pushes, runs `gh pr create --draft`, and asserts `isDraft`.
- [ ] **Branch name `<type>/<slug>`.** A regex check in `pr-open.sh` or a `pre-push` hook.
- [ ] **"`rg -n '^<<<<<<< '` must return nothing."** `git diff --check` also catches leftover conflict markers. Put it in `pre-commit`.
- [ ] **Title `type(scope): description`, scopes from commitlint.** Pipe the title into `commitlint` when the repo has a config, otherwise a regex. Research: `amannn/action-semantic-pull-request` for repos that want CI enforcement.
- [ ] **Description shape** (section 4):
  - at most 150 words outside `<details>` and code fences,
  - only the allowed slots, in order,
  - mermaid chart at most 8 nodes,
  - "How to review" at most 5 steps,
  - evidence only inside `<details>`.
  - A `pr-body-lint.sh`. Research: counting mermaid nodes by regex vs a mermaid parser.
- [ ] **Production diff command** (lines 327-333). Move it to `scripts/prod-diff.sh` with per-repo extra exclusions from a config file.
- [ ] **"Run `gh pr ready` only when the user says to."** `permissions.ask` on `Bash(gh pr ready:*)`.
- [ ] **"Run the unslop skill over the body."** The unslop linter (section 21) on the body file before `gh pr edit`.
- [ ] **"Never `--force`."** Covered by the global hook in section 4.

Stays prose: what goes in each slot, when to draw the chart, QA honesty, the report to the user.

---

## 17. Skill: grill-me

File: `ai/.claude/skills/grill-me/SKILL.md`.

Mostly judgment. Small items:

- [ ] Lines that restate what the AskUserQuestion schema already enforces (at most 4 questions, 2-4 options). Delete them instead of encoding them.
- [ ] "Do not add an Other option." Not enforced by the tool schema. Research: whether a `PreToolUse` hook on AskUserQuestion could reject an option labeled Other. Probably not worth it.

Stays prose: the design tree, frontier rounds, facts vs decisions, finishing.

---

## 18. Skill: mise

Files: `ai/.claude/skills/mise/SKILL.md`, `references/*.md`, `scripts/validate-mise.sh`, `scripts/mise-tool-lookup.sh`.

This skill already has a gate. The work is closing the gap between the prose and the gate.

Candidates for `validate-mise.sh`:

- [ ] "Pin the major, never `latest` or `*` in a repo config." Fail on these values in `[tools]`. Skip the global config, where the skill allows `latest`.
- [ ] "One config per repo root, no nested `mise.toml`." `find` for nested configs below the root.
- [ ] "`.tool-versions` leftovers silently win, delete them." Fail when one exists.
- [ ] "Idiomatic version files stay off." Fail on `idiomatic_version_file_enable_tools` in a repo config.
- [ ] "Past roughly five lines, move a task to `mise-tasks/`." Warn on a `run` longer than 5 lines. Research: parse TOML with `yq -p toml` or `taplo`.
- [ ] "Exactly four `_` modules." Fail on an unknown `_.` key in `[env]`.
- [ ] "`redactions` is top level, not inside `[env]`." Fail on `[env] redactions`.
- [ ] ".env is gitignored, with a committed .env.example beside it." Check both.

Candidates as hooks:

- [ ] "Never `mise trust -a`." `PreToolUse` deny on `mise trust -a` and `mise trust --all`.
- [ ] "Never hand-edit `mise.lock`." `PreToolUse` deny on Edit/Write for `mise.lock`. Consider extending it to every lockfile: `*.lock`, `go.sum`, `package-lock.json`, `pnpm-lock.yaml`, `.terraform.lock.hcl`.
- [ ] "Don't write a tool name or backend prefix from memory." Not checkable after the fact. `mise install` already fails on a wrong name, so this prose may be redundant.

Candidates for deletion:

- [ ] "`mise init` does not exist. Do not suggest it." The CLI errors on it, so the mistake corrects itself.
- [ ] "Read `mise backends ls` rather than trusting a list." The lookup script already does this.

Stays prose: precedence diagnosis, backend preference order, `depends` ordering, trust tradeoffs, direnv migration.

---

## 19. Skill: ponytail

File: `ai/.claude/skills/ponytail/SKILL.md`.

Mostly judgment, and your memory notes mark it as load-bearing. Small items only:

- [ ] "Already-installed dependency solves it? ... Never add a new one for what a few lines can do." A check that flags new entries in dependency manifests (`package.json`, `go.mod`, `pyproject.toml`, `Cargo.toml`) in the diff and asks for a reason. Could feed merge-risk (section 9) instead of being its own hook.
- [ ] "Lazy code without its test is unfinished." Same weak heuristic as section 4.

Stays prose: the ladder, the rules, intensity levels, when not to be lazy.

---

## 20. Skill: tofu-dev

Files: `ai/.claude/skills/tofu-dev/SKILL.md`, `references/*.md`, `scripts/validate-tofu.sh`, `assets/module-template/`.

First fix the two bugs in section 1 (the `required_version` contradiction and the missing `.tflint.hcl`).

Candidates for a shipped `.tflint.hcl`:

- [ ] `aws_resource_missing_tags` with `ManagedBy` and `Environment`.
- [ ] `terraform_naming_convention` (snake_case).
- [ ] `terraform_typed_variables`, `terraform_documented_variables`, `terraform_documented_outputs`.
- [ ] `terraform_standard_module_structure` (main, variables, outputs files).
- [ ] `terraform_required_providers`, `terraform_required_version`.
- [ ] `terraform_module_version` (registry modules must have a version).
- [ ] `terraform_unused_declarations`.
- Research: which of these the `recommended` preset already turns on, and whether the AWS ruleset plugin version needs pinning.

Candidates for `validate-tofu.sh` (grep or HCL checks):

- [ ] No `provider` block under `modules/`.
- [ ] No `backend` block under `modules/`.
- [ ] No `dynamodb_table`; `use_lockfile = true` present in every backend.
- [ ] No `terraform.workspace`.
- [ ] No `data "aws_iam_policy_document"`.
- [ ] No inline `trivy:ignore` or `tfsec:ignore`.
- [ ] Every `.trivyignore.yaml` entry has a `statement`.
- [ ] No tracked `*.tfvars` other than `example.tfvars`.
- [ ] No `providers.tf`, `locals.tf`, or numbered files like `main-2.tf`.
- [ ] Every registry module uses a `~> N.0` pin.
- [ ] Warn when a pinned major is older than `tofu-module-latest.sh` reports.
- [ ] Every module's `main.tf` starts with `locals { name, tags }`.
- [ ] Env roots require `>= 1.10` (native S3 lockfile).
- Research: conftest with HCL2 parsing vs plain grep. conftest is more accurate but adds a tool and Rego.

Candidates as hooks:

- [ ] "`tofu`, not `terraform`." `PreToolUse` deny on Bash commands starting with `terraform ` (with the space, so `terraform-docs` still runs).

Candidates for deletion or reduction:

- [ ] The "Response contract" (lines 13-21) is an answer format, not a rule about the code. Decide whether it earns its place.

Stays prose: preferring `terraform-aws-modules`, the two-tier layout, the secrets model, which resource is primary (`this`), mock-test design.

---

## 21. Skill: unslop

File: `ai/.claude/skills/unslop/SKILL.md`.

Candidate: a Vale style package `Unslop/`, one rule file per stable id, so Vale messages cite the same numbers as the skill.

| Rule | Vale rule type | Notes |
|---|---|---|
| 3 -ing phrases | `existence` | List of the named verbs in -ing form after a comma |
| 4 vague attributions | `existence` | Phrase list |
| 7 AI vocabulary | `existence` | Word list from the skill |
| 8 fancy "is" | `substitution` | `serves as` -> `is` |
| 9 not just X but Y | `existence` | Regex |
| 12 false ranges | `existence` | `from X to Y`, high false-positive rate, maybe warning level |
| 13 em and en dashes | `existence` | Also in Google style (`Google.EmDash`) |
| 17 title case headings | `capitalization` | `Google.Headings` does this |
| 18 emojis | `existence` | Unicode ranges |
| 19 non-ASCII punctuation | `existence` | Curly quotes, arrows |
| 20 chatbot phrases | `existence` | Phrase list |
| 21 sycophancy | `existence` | Phrase list |
| 23 filler phrases | `substitution` | `in order to` -> `to` |
| 24 hedging | `existence` | Stacked modals regex |
| 26 metaphor nouns | `existence` | Word list; expect false positives on technical senses |
| 29 passive voice | `write-good.Passive` | Off-the-shelf |
| 30 adverbs | `write-good.Weasel` or custom | Off-the-shelf as a start |
| 31 plain words | `substitution` | `utilize` -> `use` |

Wiring:

- [ ] Run Vale from the `commit-msg` hook, from the `*.md` `PostToolUse` hook, and on PR bodies in gh-pr.
- [ ] A test that every rule id in `SKILL.md` that has a Vale rule maps to a file named after it, and the reverse.

Research:

- Vale is not installed. Check the mise registry name.
- Vale scoping: skip fenced code, inline code and blockquotes (the skill's "Don't" list). Vale skips code by default; check blockquotes.
- Whether Vale reads commit messages from stdin.

Stays prose: rules 10, 11, 14, 15, 16, 25, 27, 28, 32, 33, and the whole "Don't" list.

---

## 22. Infrastructure to host the checks

The repo has no task runner, git hooks or CI today. Decide these before building individual checks.

- [ ] **Where scripts live.** Skill-specific checks stay in `skills/<name>/scripts/` so they ship with the skill. Shared review scripts (`scope.sh`, `merge-findings`, `score`) need a home that both Claude and opencode can reach. Remember that everything under `ai/` gets stowed into `$HOME`.
- [ ] **Task runner.** A repo-root `mise.toml` with `lint`, `test`, `check` tasks. Research: does a root `mise.toml` conflict with the `mise` stow package?
- [ ] **Git hooks.** Research: `hk` (mise ecosystem) vs lefthook vs a plain `core.hooksPath` directory. Decide which hooks are global (commit-msg, protected branch) and which are per repo.
- [ ] **Claude hooks.** Global hooks go in `ai/.claude/settings.json`. Agent-scoped and skill-scoped hooks go in frontmatter. Put hook scripts in one folder, for example `ai/.claude/hooks/`.
- [ ] **CI.** A `.github/workflows/ci.yml` that runs `mise run check`. It should follow the actions skill and pass its own linter (section 15).
- [ ] **Tool installs.** Not installed today: vale, shfmt, gitleaks, conftest, bats. In the global mise config: actionlint, shellcheck, zizmor, pinact, tflint, trivy. Installed: markdownlint-cli2, jq, yq, rg. Check each with `mise ls`: a shim without a global version does not run.

## Suggested order

1. Section 1 bugs.
2. Section 4 and 5b hooks: protected branch, force push, lockfile edits, reviewer read-only.
3. Section 2 parity generator and section 3 tests.
4. Section 15 actions linters.
5. Section 20 `.tflint.hcl` and gate checks.
6. Section 21 Vale style.
7. Sections 12 and 13: the `/verify` workflow with JSON merge, and section 9 scoring.
