#!/usr/bin/env bash
# Simulate a bad deploy: bump VERSION to v2 AND set CRASH_AT_START=1.
# Rolling-update with maxUnavailable=0 will surge a new pod, see it never reach
# Ready, and refuse to bring down any v1 pods — so the app stays available,
# but the rollout stalls. The recovery is `kubectl rollout undo`.
set -euo pipefail

kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/env/0/value","value":"v2-broken"},
  {"op":"add","path":"/spec/template/spec/containers/0/env/-","value":{"name":"CRASH_AT_START","value":"1"}}
]'

echo
echo "▶ chaos injected — rollout will stall:"
echo "    kubectl -n chaos-lab rollout status deployment/chaos-app --timeout=60s"
echo "    kubectl -n chaos-lab get pods   # new v2 pod CrashLoopBackOff; old v1 still serving"
echo
echo "▶ recover with rollback to last good revision:"
echo "    kubectl -n chaos-lab rollout history deployment/chaos-app"
echo "    kubectl -n chaos-lab rollout undo deployment/chaos-app"
echo "    # or: ./bin/chaos.sh heal"
