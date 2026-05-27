#!/usr/bin/env bash
# Force the container to allocate 200MB on start, while the memory limit is 128MB.
# Expected result: OOMKilled. The cgroup OOM-killer reaps the process; restart
# policy cycles it; status reports Last State = Terminated, Reason = OOMKilled.
set -euo pipefail

kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"add","path":"/spec/template/spec/containers/0/env/-","value":{"name":"MEMORY_LEAK_MB","value":"200"}}
]'

echo
echo "▶ chaos injected — watch for OOMKilled status:"
echo "    kubectl -n chaos-lab get pods -w"
echo "    kubectl -n chaos-lab describe pod -l app=chaos-app | grep -A2 'Last State'"
echo
echo "▶ heal:"
echo "    ./bin/chaos.sh heal"
