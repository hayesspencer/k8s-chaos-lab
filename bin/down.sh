#!/usr/bin/env bash
# Tear down the chaos lab. Asks for confirmation unless FORCE=1.

set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-chaos-lab}"

if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
    echo "cluster '$CLUSTER_NAME' not found, nothing to do"
    exit 0
fi

if [ "${FORCE:-0}" != "1" ]; then
    read -r -p "Delete kind cluster '$CLUSTER_NAME'? [y/N] " ans
    case "$ans" in
        y|Y|yes|YES) ;;
        *) echo "aborted"; exit 0 ;;
    esac
fi

kind delete cluster --name "$CLUSTER_NAME"
echo "✓ cluster '$CLUSTER_NAME' deleted"
