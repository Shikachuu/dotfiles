#!/usr/bin/env bash
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PINACT_ARGS=()
DIR=""
for arg in "$@"; do
    case "$arg" in
        --fix) PINACT_ARGS=(run) ;;
        --update) PINACT_ARGS=(run -u) ;;
        -*) echo "unknown flag: $arg (use --fix or --update)" >&2; exit 1 ;;
        *) DIR="$arg" ;;
    esac
done

DIR="${DIR:-$PWD}"
[ -d "$DIR/.github" ] || { echo "no .github directory in $DIR" >&2; exit 1; }
cd "$DIR"

if [ -z "${LINT_ACTIONS_IN_MISE:-}" ] && command -v mise >/dev/null && mise env -q >/dev/null 2>&1; then
    LINT_ACTIONS_IN_MISE=1 MISE_EXEC_AUTO_INSTALL=false exec mise exec -- "$SKILL_DIR/scripts/lint-actions.sh" "$@"
fi

TOOLS=(actionlint shellcheck zizmor)
(( ${#PINACT_ARGS[@]} )) && TOOLS+=(pinact)
for tool in "${TOOLS[@]}"; do
    command -v "$tool" >/dev/null || { echo "$tool not found: mise use -g $tool" >&2; exit 1; }
done

GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
if [ -z "$GH_TOKEN" ] && command -v gh >/dev/null; then
    GH_TOKEN="$(gh auth token 2>/dev/null || true)"
fi
ZIZMOR=(zizmor --pedantic --no-progress)
if [ -n "$GH_TOKEN" ]; then
    export GH_TOKEN GITHUB_TOKEN="${GITHUB_TOKEN:-$GH_TOKEN}"
else
    unset GH_TOKEN
    ZIZMOR+=(--offline)
    echo "no GitHub token: zizmor runs offline and skips the version comment check" >&2
fi

project_config=0
for f in zizmor.yml zizmor.yaml .github/zizmor.yml .github/zizmor.yaml; do
    [ -f "$f" ] && project_config=1
done
(( project_config )) || ZIZMOR+=(--config "$SKILL_DIR/assets/zizmor.yml")

export PINACT_GLOBAL_CONFIG="${PINACT_GLOBAL_CONFIG:-$SKILL_DIR/assets/pinact.yaml}"

FAILED=0
if (( ${#PINACT_ARGS[@]} )); then
    pinact "${PINACT_ARGS[@]}" || FAILED=1
fi
if [ -d .github/workflows ]; then
    actionlint || FAILED=1
fi
"${ZIZMOR[@]}" . || FAILED=1
exit "$FAILED"
