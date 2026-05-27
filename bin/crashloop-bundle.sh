#!/usr/bin/env bash
# Collect evidence for every pod in CrashLoopBackOff: describe, current logs,
# and previous-container logs (the key bit — that's where the crash reason lives).
# Output is a tar.gz so it can be attached to a ticket in one shot.
#
# Heritage: this is the productized version of
#   sre-interview-prep/bash/kubernetes/02-crashloop-debug.sh

set -euo pipefail

NAMESPACE="${NAMESPACE:-chaos-lab}"
OUT_DIR="${OUT_DIR:-/tmp/crashloop-bundle-$(date +%Y%m%dT%H%M%S)}"

log() { printf "\033[1;36m▶\033[0m %s\n" "$*"; }
ok()  { printf "\033[1;32m✓\033[0m %s\n" "$*"; }

mkdir -p "$OUT_DIR"
log "collecting into $OUT_DIR (namespace=$NAMESPACE)"

# jsonpath that pairs container name + waiting reason for every container in every pod.
# Joined with newlines so awk can filter rows independently — avoids the
# multi-container-pod miss noted in ANSWERS.md.
template='{range .items[*]}{.metadata.name}{"\t"}{range .status.containerStatuses[*]}{.name}{":"}{.state.waiting.reason}{"\n"}{end}{end}'

found=0
while IFS=$'\t' read -r pod container_info; do
    [ -z "$pod" ] && continue
    # container_info looks like "chaos-app:CrashLoopBackOff" for the offending container.
    case "$container_info" in
        *:CrashLoopBackOff)
            container="${container_info%%:*}"
            found=$((found + 1))
            log "$pod (container=$container) is CrashLoopBackOff — collecting"

            pod_dir="$OUT_DIR/$pod"
            mkdir -p "$pod_dir"

            kubectl -n "$NAMESPACE" describe pod "$pod" > "$pod_dir/describe.txt" 2>&1 || true
            kubectl -n "$NAMESPACE" logs "$pod" -c "$container" --tail=500 > "$pod_dir/current.log" 2>&1 || true
            kubectl -n "$NAMESPACE" logs "$pod" -c "$container" --previous --tail=500 > "$pod_dir/previous.log" 2>&1 || true
            kubectl -n "$NAMESPACE" get pod "$pod" -o yaml > "$pod_dir/pod.yaml" 2>&1 || true
            ;;
    esac
done < <(kubectl -n "$NAMESPACE" get pods -o jsonpath="$template")

if [ "$found" -eq 0 ]; then
    ok "no pods in CrashLoopBackOff in namespace '$NAMESPACE'"
    rm -rf "$OUT_DIR"
    exit 0
fi

bundle="${OUT_DIR}.tar.gz"
tar -czf "$bundle" -C "$(dirname "$OUT_DIR")" "$(basename "$OUT_DIR")"
rm -rf "$OUT_DIR"

ok "collected $found crashlooping pod(s) → $bundle"
echo
echo "Attach this to your ticket. Contents per pod:"
echo "  describe.txt   — events + container statuses"
echo "  current.log    — last 500 lines of the live container"
echo "  previous.log   — last 500 lines of the *previously crashed* container (the actual crash)"
echo "  pod.yaml       — full pod spec"

exit 1   # non-zero so this fits in alert pipelines
