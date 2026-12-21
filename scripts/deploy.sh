#!/usr/bin/env bash
# deploy.sh [environment]: same chart and script everywhere; only the values change.
source "$(dirname "$0")/lib.sh"
environment=${1:-dev}

kubectl --context "$KUBE_CONTEXT" apply -f policy/admission -f deploy/namespace.yaml

# The API goes first: nginx refuses to start when it cannot resolve its upstream.
for svc in "${SERVICES[@]}"; do
  image=$(image_for "$svc")
  case ${LOAD:-minikube} in
    minikube) # stream the archive in, which works for both docker and podman
      mkdir -p reports
      "$ENGINE" save -o reports/load.tar "$image"
      minikube -p "$KUBE_CONTEXT" image load reports/load.tar
      rm reports/load.tar ;;
    kind) kind load docker-image --name "${KIND_CLUSTER:-devsecops}" "$image" ;;
    none) ;; # the cluster pulls from a real registry
  esac
  say "Deploying $image"
  ref=(--set "image.repository=$REGISTRY/$svc,image.tag=$(tag_for "$svc")")
  if [[ -n ${SIGNER:-} ]]; then
    # Resolve the tag once, verify that digest, deploy that digest: a tag moved in
    # between cannot swap the image.
    digest=$("$ENGINE" buildx imagetools inspect "$image" --format '{{.Manifest.Digest}}')
    cosign verify "$REGISTRY/$svc@$digest" --certificate-identity "$SIGNER" \
      --certificate-oidc-issuer https://token.actions.githubusercontent.com >/dev/null
    ref+=(--set "image.digest=$digest")
  fi
  # Wait for readiness; on failure Helm restores the previous release by itself.
  h upgrade --install "$svc" charts/app-service -f "deploy/$svc.yaml" -f "deploy/env-$environment.yaml" \
    "${ref[@]}" --rollback-on-failure --wait --timeout 4m
done
