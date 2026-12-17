---
name: actions
description: Use when creating, editing, reviewing, debugging, or splitting GitHub Actions CI/CD workflows and composite actions under .github/ (workflow YAML, jobs, matrix builds, runners). Activate when the user says "set up CI for this repo", "add a CI/CD or deploy workflow", "pin actions to commit SHAs", "this workflow is too big, split it up", "extract a reusable or composite action", "the pipeline / release-please is broken", "cache dependencies in CI", "add concurrency cancellation to PR checks", "only run jobs when certain paths change", "bump an action to the latest version", or "give a workflow a dynamic run name".
---

# GitHub Actions

## Gate

Run the skill's `scripts/lint-actions.sh [--fix | --update] [dir]` after every edit under
`.github/` until it exits 0. It runs actionlint and zizmor. `--fix` pins actions with pinact
first, `--update` bumps them to the newest release at least 7 days old.

- Fix findings in the YAML. Add an ignore only when the user agrees.
- The gate uses the project's pinned binaries and falls back to the global ones. If a tool
  is in neither, run `mise use -g <tool>`.
- The project's `zizmor.yml` or `.pinact.yaml` wins. Without one the gate uses `assets/`.
- Never type a SHA or version. Write `uses: owner/repo@v4` and run `--fix`. Bump with
  `--update`, never bare `pinact run -u`.

## Rules the gate does not check

- Every step has a `name`. Every workflow has a quoted `run-name` templated from `github.*`
  or `inputs.*`. Unquoted, ` #` starts a YAML comment and silently cuts the value.
- PR checks share a concurrency group with `cancel-in-progress: true`.
- A deploy sets `cancel-in-progress: false` and one group per environment, because a canceled
  deploy can leave a release half applied.
- No comments except the `# vX.Y.Z` after a pin and a note on a real workaround.
- A composite action has at least two steps.

## Before writing a pipeline

- Read how the repo builds, tests, lints and pins its toolchain. Do not assume a stack.
- Call the project's own commands. If one is missing, add it to the project's manifest so
  local and CI share it.
- Install the toolchain the way the repo pins it. Tell the user when a `setup-*` action
  would be much faster.
- Ask when two sources pin different versions of a tool or the manager is unclear.

## Structure

- Split files by domain and cadence: `ci.yml`, `deploy.yml`, `release.yml`, `governance.yml`.
  Same-cadence work stays in one file with several `on:` triggers and `if:` guards.
- A composite action (`.github/actions/<name>/action.yml`) shares steps inside the caller's
  job. A reusable workflow shares a whole job. Use the workflow when the unit needs secrets.
- In a monorepo, gate jobs on `dorny/paths-filter` outputs.

## Caching

- Prefer a setup action's built-in cache.
- A dependency cache keys on the lockfile: `${{ runner.os }}-deps-${{ hashFiles('<lockfile>') }}`.
- An incremental tool cache (golangci-lint, build caches) appends `-${{ github.run_id }}` to
  the key and lists the same key without it under `restore-keys`. Caches are immutable, so a
  stable key never takes new entries.
