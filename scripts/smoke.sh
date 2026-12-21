#!/usr/bin/env bash
# Proves the whole path works: browser -> web -> NetworkPolicy -> API.
source "$(dirname "$0")/lib.sh"
port=${PORT:-18080}
k port-forward svc/web "$port:8080" >/dev/null 2>&1 &
trap 'kill %1 2>/dev/null || true' EXIT
base=http://localhost:$port

for _ in {1..20}; do curl -fsS -o /dev/null "$base/healthz" 2>/dev/null && break; sleep 0.5; done

expect() { # description, expected status, curl args...
  local got; got=$(curl -s -m 15 -o /dev/null -w '%{http_code}' "${@:3}" || true)
  if [[ $got == "$2" ]]; then echo "ok    $1"; else echo "FAIL  $1: expected $2, got $got"; exit 1; fi
}
expect "page loads" 200 "$base/"
expect "accounts are listed through the proxy" 200 "$base/api/accounts"
expect "bad transfer is rejected" 400 -H 'Content-Type: application/json' \
  -d '{"from":"ACC-1","to":"ACC-2","amount":-1}' "$base/api/transfers"
expect "actuator is not exposed" 404 "$base/actuator/health"
