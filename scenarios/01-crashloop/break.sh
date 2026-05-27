#!/usr/bin/env bash
# Inject CRASH_AT_START=1 so the container exits immediately on every start.
# Expected result: pods cycle through CrashLoopBackOff with growing back-off intervals.
set -euo pipefail

kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"add","path":"/spec/template/spec/containers/0/env/-","value":{"name":"CRASH_AT_START","value":"1"}}
]'

echo
echo "▶ chaos injected — watch for CrashLoopBackOff:"
echo "    kubectl -n chaos-lab get pods -w"
echo
echo "▶ collect evidence:"
echo "    ./bin/crashloop-bundle.sh"
echo
echo "▶ heal:"
echo "    ./bin/chaos.sh heal"
