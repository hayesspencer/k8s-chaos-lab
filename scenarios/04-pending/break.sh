#!/usr/bin/env bash
# Set the CPU request to something the node can't satisfy. With a single kind
# node, requesting more cores than the host exposes leaves the pod Pending forever.
set -euo pipefail

kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/requests/cpu","value":"32"},
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/limits/cpu","value":"32"}
]'

echo
echo "▶ chaos injected — pods will be Pending (Unschedulable):"
echo "    kubectl -n chaos-lab get pods"
echo "    kubectl -n chaos-lab describe pod -l app=chaos-app | grep -A2 Events"
echo
echo "▶ heal:"
echo "    ./bin/chaos.sh heal"
