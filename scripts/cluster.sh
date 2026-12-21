#!/usr/bin/env bash
# cluster.sh up|down. Calico is needed because minikube's default network ignores NetworkPolicy.
source "$(dirname "$0")/lib.sh"
case ${1:-} in
  up)
    minikube status -p "$KUBE_CONTEXT" >/dev/null 2>&1 \
      || minikube start -p "$KUBE_CONTEXT" --driver="$ENGINE" --container-runtime=containerd \
        --cni=calico --cpus=4 --memory=5g --addons=metrics-server
    ;;
  down) minikube delete -p "$KUBE_CONTEXT" ;;
  *) echo "usage: cluster.sh up|down" >&2; exit 2 ;;
esac
