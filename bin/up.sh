#!/usr/bin/env bash
# Bring up the chaos lab: kind cluster + chaos-app image loaded + base manifests applied.
# Idempotent — re-running is safe and fast.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLUSTER_NAME="${CLUSTER_NAME:-chaos-lab}"
IMAGE="${IMAGE:-chaos-app:v1}"

log()  { printf "\033[1;36m▶\033[0m %s\n" "$*"; }
ok()   { printf "\033[1;32m✓\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m⚠\033[0m %s\n" "$*" >&2; }

require() {
    command -v "$1" >/dev/null 2>&1 || { warn "missing required tool: $1"; exit 1; }
}

require kind
require kubectl
require docker

if kind get clusters | grep -qx "$CLUSTER_NAME"; then
    ok "cluster '$CLUSTER_NAME' already exists"
else
    log "creating kind cluster '$CLUSTER_NAME'..."
    kind create cluster --name "$CLUSTER_NAME" --config "$ROOT_DIR/k8s/base/kind-config.yaml"
fi

kubectl cluster-info --context "kind-$CLUSTER_NAME" >/dev/null

log "building image $IMAGE..."
docker build -t "$IMAGE" "$ROOT_DIR/app" >/dev/null

log "loading image into kind cluster..."
kind load docker-image "$IMAGE" --name "$CLUSTER_NAME"

log "applying base manifests..."
kubectl apply -f "$ROOT_DIR/k8s/base/namespace.yaml"
kubectl apply -f "$ROOT_DIR/k8s/base/deployment.yaml"
kubectl apply -f "$ROOT_DIR/k8s/base/service.yaml"

log "waiting for chaos-app rollout..."
kubectl -n chaos-lab rollout status deployment/chaos-app --timeout=120s

ok "ready"
echo
echo "Try: kubectl -n chaos-lab get pods"
echo "Or:  ./bin/chaos.sh <scenario>"
