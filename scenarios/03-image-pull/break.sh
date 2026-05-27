#!/usr/bin/env bash
# Point the deployment at a tag that doesn't exist. Since imagePullPolicy is Never,
# kubelet reports ErrImageNeverPull. With IfNotPresent or Always you'd see
# ErrImagePull → ImagePullBackOff — same diagnosis, different exact status.
set -euo pipefail

kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/image","value":"chaos-app:does-not-exist"}
]'

echo
echo "▶ chaos injected — watch for ErrImageNeverPull / ImagePullBackOff:"
echo "    kubectl -n chaos-lab get pods -w"
echo "    kubectl -n chaos-lab describe pod -l app=chaos-app | tail -20"
echo
echo "▶ heal:"
echo "    ./bin/chaos.sh heal"
