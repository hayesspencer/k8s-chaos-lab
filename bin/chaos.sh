#!/usr/bin/env bash
# Chaos dispatcher. Runs a named scenario's break script.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SCENARIOS_DIR="$ROOT_DIR/scenarios"

list_scenarios() {
    echo "Available scenarios:"
    for d in "$SCENARIOS_DIR"/*/; do
        name=$(basename "$d")
        # First line of README after the heading, if present.
        summary=""
        if [ -f "$d/README.md" ]; then
            summary=$(awk '/^# / {found=1; next} found && NF {print; exit}' "$d/README.md")
        fi
        printf "  %-25s %s\n" "$name" "$summary"
    done
}

if [ $# -lt 1 ]; then
    list_scenarios
    echo
    echo "Usage: $0 <scenario>"
    echo "       $0 heal       # restore base state (re-apply base manifests, restart rollout)"
    exit 0
fi

target="$1"
shift || true

if [ "$target" = "heal" ]; then
    echo "▶ healing: deleting deployment and re-applying base..."
    # Delete + re-apply is more reliable than apply/replace when scenarios have
    # mutated the spec in ways the three-way-merge annotation doesn't track
    # (e.g., env entries added by `kubectl patch --type=json`). The Service
    # we just re-apply — it doesn't accumulate state.
    kubectl -n chaos-lab delete deployment/chaos-app --ignore-not-found --wait=true
    kubectl apply -f "$ROOT_DIR/k8s/base/deployment.yaml"
    kubectl apply -f "$ROOT_DIR/k8s/base/service.yaml"
    kubectl -n chaos-lab rollout status deployment/chaos-app --timeout=120s
    echo "✓ healed"
    exit 0
fi

if [ ! -d "$SCENARIOS_DIR/$target" ]; then
    echo "unknown scenario: $target" >&2
    echo
    list_scenarios
    exit 2
fi

script="$SCENARIOS_DIR/$target/break.sh"
if [ ! -x "$script" ]; then
    echo "scenario '$target' has no executable break.sh" >&2
    exit 2
fi

echo "▶ running scenario: $target"
exec "$script" "$@"
