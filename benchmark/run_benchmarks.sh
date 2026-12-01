#!/usr/bin/env bash
# Runs every model on every task of benchmark/tasks/, in exam conditions
# (moulinette run-agent, 900 s timeout), then validates each solution.
# Results: $RUNS/<model>/<task>/{solution.json,agent.log,validate.log}
#
# Usage:   bash benchmark/run_benchmarks.sh [model-filter]
#   model-filter      only run the models whose name contains this text
# Environment:
#   RUNS              output directory (default: benchmark/runs)
#   MOULINETTE        moulinette directory (default: ../moulinette)
#   VALIDATE_PREFIX   command prepended to the validation, e.g. "unshare -r"
#                     on machines with rootless Docker
#
# A run that already has a validation result is skipped, so the script can
# be relaunched after a quota error. Delete a run's validate.log to redo it.
set -u

BENCH="$(cd "$(dirname "$0")" && pwd)"
REPO="$(dirname "$BENCH")"
MOULINETTE="${MOULINETTE:-$REPO/../moulinette}"
RUNS="${RUNS:-$BENCH/runs}"
VALIDATE_PREFIX="${VALIDATE_PREFIX:-}"
FILTER="${1:-}"

# provider URL | model name
MODELS='
https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.5-flash-lite
https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.5-flash
https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.1-flash-lite
https://generativelanguage.googleapis.com/v1beta/openai/|gemma-4-31b-it
https://api.groq.com/openai/v1|qwen/qwen3.8-27b
https://api.groq.com/openai/v1|openai/gpt-oss-120b
https://api.groq.com/openai/v1|openai/gpt-oss-20b
https://openrouter.ai/api/v1|nvidia/nemotron-3-ultra-550b-a55b:free
https://openrouter.ai/api/v1|nvidia/nemotron-3.5-super-vl:free
https://openrouter.ai/api/v1|google/gemma-4-31b-it:free
'

# https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.5-flash-lite OK
# https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.5-flash
# https://generativelanguage.googleapis.com/v1beta/openai/|gemini-3.1-flash-lite OK
# https://generativelanguage.googleapis.com/v1beta/openai/|gemma-4-31b-it FIABILITY.    <----
# https://api.groq.com/openai/v1|qwen/qwen3.8-27b OK
# https://api.groq.com/openai/v1|openai/gpt-oss-120b OK
# https://api.groq.com/openai/v1|openai/gpt-oss-20b INCOMPATIBLITY
# https://openrouter.ai/api/v1|nvidia/nemotron-3-ultra-550b-a55b:free OK
# https://openrouter.ai/api/v1|nvidia/nemotron-3.5-super-vl:free                        <----
# https://openrouter.ai/api/v1|google/gemma-4-31b-it:free FIABILITY


for task_file in "$BENCH"/tasks/*.json; do
  task="$(basename "$task_file" .json)"
  while IFS='|' read -r url model; do
    [ -z "$model" ] && continue
    case "$model" in *"$FILTER"*) ;; *) continue ;; esac

    dir="$RUNS/$(echo "$model" | tr '/:' '__')/$task"
    if grep -q "^Overall" "$dir/validate.log" 2>/dev/null; then
      echo "skip  $model / $task (already done)"
      continue
    fi
    mkdir -p "$dir"
    dir="$(cd "$dir" && pwd)"
    echo "run   $model / $task"

    (cd "$REPO" && uv run --project "$MOULINETTE" moulinette_eval run-agent 900 \
      "uv run python -m agent_swebench --task-file '$task_file' --output '$dir/solution.json' --model-name '$model' --provider-url '$url'") \
      > "$dir/agent.log" 2>&1
    (cd "$MOULINETTE" && $VALIDATE_PREFIX uv run moulinette_eval validate swebench \
      "$task_file" "$dir/solution.json") > "$dir/validate.log" 2>&1

    grep -E "^Overall" "$dir/validate.log" || echo "      validation did not finish, see $dir/validate.log"
    docker ps -a --format '{{.Names}}' | grep '^smith-' && echo "      WARNING: container left behind"
  done <<< "$MODELS"
done