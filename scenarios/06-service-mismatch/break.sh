#!/usr/bin/env bash
# Pods are Running. Service selector no longer matches them.
# Result: service has zero endpoints; in-cluster DNS resolves, but connections refuse/timeout.
# This is one of the most common production gotchas after a label rename refactor.
set -euo pipefail

kubectl -n chaos-lab patch service chaos-app --type=json -p='[
  {"op":"replace","path":"/spec/selector","value":{"app":"chaos-app-renamed"}}
]'

echo
echo "▶ chaos injected — pods are Running but service has no endpoints:"
echo "    kubectl -n chaos-lab get pods                            # all Running"
echo "    kubectl -n chaos-lab get endpoints chaos-app             # <none>"
echo "    kubectl -n chaos-lab get endpointslices -l kubernetes.io/service-name=chaos-app"
echo
echo "▶ heal:"
echo "    ./bin/chaos.sh heal"
