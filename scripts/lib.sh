# shellcheck shell=bash disable=SC2034
# Shared by every script. All CI systems call these scripts, so they behave the same.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

SERVICES=(accounts-api web)
ENGINE=${ENGINE:-docker}                 # or podman
REGISTRY=${REGISTRY:-bank.local}
NAMESPACE=${NAMESPACE:-bank-dev}
KUBE_CONTEXT=${KUBE_CONTEXT:-devsecops}

# Tool versions, in one place. Never "latest": a scanner update must be a reviewed change.
GITLEAKS=ghcr.io/gitleaks/gitleaks:v8.30.1
TRIVY=ghcr.io/aquasecurity/trivy:0.77.0
CONFTEST=docker.io/openpolicyagent/conftest:v0.71.1
KUBECONFORM=ghcr.io/yannh/kubeconform:v0.8.0
ACTIONLINT=docker.io/rhysd/actionlint:1.7.12
HADOLINT=docker.io/hadolint/hadolint:v2.17.0
SHELLCHECK=docker.io/koalaman/shellcheck:v0.11.0
ZAP=ghcr.io/zaproxy/zaproxy:2.17.0

# Docker Desktop leaves behind a config that names a missing credential helper, which
# breaks every pull. In that case use a private config and leave the user's file alone.
if [[ $ENGINE == docker && -z ${DOCKER_CONFIG:-} && -z ${CI:-} ]] \
  && grep -q '"credsStore": *"desktop"' ~/.docker/config.json 2>/dev/null \
  && ! command -v docker-credential-desktop >/dev/null; then
  DOCKER_HOST=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
  DOCKER_CONFIG=$PWD/.docker
  mkdir -p "$DOCKER_CONFIG"
  echo '{"cliPluginsExtraDirs":["/opt/homebrew/lib/docker/cli-plugins"]}' >"$DOCKER_CONFIG/config.json"
  export DOCKER_HOST DOCKER_CONFIG
fi

say() { printf '\n==> %s\n' "$*"; }

# CI passes TAG (the commit). Locally the tag is a hash of the source, so a changed
# file always gives a new tag and Kubernetes always notices.
tag_for() {
  if [[ -n ${TAG:-} ]]; then echo "$TAG"; return; fi
  find "apps/$1" -type f -not -path '*/node_modules/*' -not -path '*/dist/*' -not -path '*/target/*' -print0 \
    | LC_ALL=C sort -z | xargs -0 shasum | shasum | cut -c1-12
}
image_for() { echo "$REGISTRY/$1:$(tag_for "$1")"; }

in_container() { # image, args...: read-only view of the repo
  "$ENGINE" run --rm -v "$PWD:/repo:ro" -w /repo "$@"
}
k() { kubectl --context "$KUBE_CONTEXT" -n "$NAMESPACE" "$@"; }
h() { helm --kube-context "$KUBE_CONTEXT" -n "$NAMESPACE" "$@"; }
opskit() { PYTHONPATH=opskit "$([[ -x .venv/bin/python ]] && echo .venv/bin/python || echo python3)" -m opskit "$@"; }
