#!/usr/bin/env bash
# lab.sh list | start N | check N | reset
source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"
qa=system:serviceaccount:$NAMESPACE:qa-viewer
gate_dir=reports/lab09

# Upgrade one service with an extra fault, on top of its normal values.
upgrade() { # service, args...
  local svc=$1; shift
  h upgrade "$svc" charts/app-service -f "deploy/$svc.yaml" -f deploy/env-dev.yaml \
    --set "image.repository=$REGISTRY/$svc,image.tag=$(tag_for "$svc")" "$@"
}

reset() {
  local svc
  for svc in "${SERVICES[@]}"; do
    # A release left in pending-upgrade by lab 8 must be rolled back before anything else.
    if [[ $(h status "$svc" -o json | jq -r .info.status) == pending-* ]]; then h rollback "$svc" >/dev/null; fi
    upgrade "$svc" --wait --timeout 4m >/dev/null
  done
  k delete rolebinding,role,serviceaccount -l lab=true --ignore-not-found >/dev/null
  k delete rolebinding/qa-log-reader role/log-reader serviceaccount/qa-viewer --ignore-not-found >/dev/null
  rm -rf "$gate_dir"
}

start() {
  case $1 in
    1) upgrade accounts-api --set image.tag=2.0.0-rc1 ;;
    2) upgrade accounts-api --set tmpVolume=false ;;
    3) upgrade accounts-api --set probes.readiness=/ready ;;
    4) upgrade web --set 'network.allowTo=null' ;;
    5) upgrade accounts-api --set resources.requests.memory=64Mi,resources.limits.memory=80Mi ;;
    6) upgrade accounts-api --set targetPort=8081 ;;
    7) k create serviceaccount qa-viewer ;;
    8) # Kill Helm while it waits, exactly like a build agent that dies.
      upgrade accounts-api --set image.tag=2.0.0-rc2 --wait &
      local pid=$!
      for _ in {1..30}; do
        [[ $(h status accounts-api -o json | jq -r .info.status) == pending-upgrade ]] && break; sleep 1
      done
      pkill -9 -P "$pid" helm || true
      wait "$pid" 2>/dev/null || true ;;
    9)
      mkdir -p "$gate_dir"
      cp policy/security-gate.yaml "$gate_dir/policy.yaml"
      echo '[]' >"$gate_dir/gitleaks-repo.json"
      jq -n '{SchemaVersion: 2, Results: [{Target: "app.jar", Vulnerabilities: [{VulnerabilityID: "CVE-2099-0001",
        PkgName: "example-parser", InstalledVersion: "1.0", FixedVersion: "2.0", Severity: "CRITICAL"}]}]}' \
        >"$gate_dir/trivy-image.json" ;;
  esac >/dev/null 2>&1
}

can() { [[ $(k auth can-i "$@" --as="$qa" 2>/dev/null) == yes ]]; }

check() {
  case $1 in
    7) can list pods && can get pods --subresource=log && ! can get secrets && ! can delete pods && ! can create pods ;;
    9) grep -Eq '^block_at: HIGH' "$gate_dir/policy.yaml" && opskit gate "$gate_dir" --policy "$gate_dir/policy.yaml" >/dev/null ;;
    *)
      local svc
      for svc in "${SERVICES[@]}"; do
        [[ $(h status "$svc" -o json | jq -r .info.status) == deployed ]] || return 1
        k rollout status "deploy/$svc" --timeout=120s >/dev/null 2>&1 || return 1
      done
      # The fix must keep the protections, not remove them.
      k get networkpolicy web accounts-api >/dev/null 2>&1 || return 1
      [[ $(k get deploy accounts-api -o jsonpath='{..readOnlyRootFilesystem}') == true ]] || return 1
      scripts/smoke.sh >/dev/null ;;
  esac
}

ticket() { cat labs/0"$1"-*/ticket.md; }
case ${1:-} in start | check) [[ ${2:-} =~ ^[1-9]$ ]] || { echo "Choose a lab from 1 to 9" >&2; exit 2; } ;; esac

case ${1:-} in
  list) for d in labs/0*/; do head -1 "$d/ticket.md" | sed "s|^#|${d:6:1}. |"; done ;;
  start) echo "Preparing lab $2..."; reset; start "$2"; echo; ticket "$2"; echo; echo "When you think it is fixed: labs/lab.sh check $2" ;;
  check) if check "$2"; then echo "Lab $2: FIXED. Compare with $(echo labs/0"$2"-*/solution.md)"; else echo "Lab $2: not fixed yet"; exit 1; fi ;;
  reset) reset; echo "Healthy again" ;;
  *) echo "usage: labs/lab.sh list | start N | check N | reset" >&2; exit 2 ;;
esac
