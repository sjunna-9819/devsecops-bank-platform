#!/usr/bin/env bash
# Fast checks that need no build: run on every change.
source "$(dirname "$0")/lib.sh"

say "Python tests"
PY=$([[ -x .venv/bin/python ]] && echo .venv/bin/python || echo python3)
"$PY" -m ruff check opskit
"$PY" -m pytest -q opskit

say "Shell, Dockerfiles, GitHub workflows"
in_container "$SHELLCHECK" -x --source-path=SCRIPTDIR:SCRIPTDIR/../scripts scripts/*.sh labs/lab.sh
in_container "$HADOLINT" hadolint --ignore DL3018 --ignore DL3017 apps/*/Dockerfile
in_container "$ACTIONLINT" -color .github/workflows/*.yml

say "Policy unit tests"
in_container "$CONFTEST" verify -p policy/rego

say "Render the chart for every environment, then validate it"
mkdir -p reports
for svc in "${SERVICES[@]}"; do
  for env in dev prod openshift; do
    out=reports/$svc-$env.yaml
    helm template "$svc" charts/app-service -f "deploy/$svc.yaml" -f "deploy/env-$env.yaml" \
      --set "image.repository=$REGISTRY/$svc,image.tag=check" >"$out"
    # Route is an OpenShift type that upstream Kubernetes schemas do not contain.
    in_container "$KUBECONFORM" -strict -summary -skip Route "$out"
    in_container "$CONFTEST" test --no-color -p policy/rego "$out"
  done
done
