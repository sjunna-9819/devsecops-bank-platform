#!/usr/bin/env bash
# Passive OWASP ZAP scan of the running site. Fails only on rules marked FAIL in zap-rules.tsv.
source "$(dirname "$0")/lib.sh"
port=${PORT:-18081}
mkdir -p reports/zap && chmod 777 reports/zap && cp scripts/zap-rules.tsv reports/zap/
k port-forward --address 0.0.0.0 svc/web "$port:8080" >/dev/null 2>&1 &
trap 'kill %1 2>/dev/null || true' EXIT
sleep 3
"$ENGINE" run --rm --add-host host.docker.internal:host-gateway -v "$PWD/reports/zap:/zap/wrk" "$ZAP" \
  zap-baseline.py -t "http://host.docker.internal:$port" -c zap-rules.tsv -I -J report.json -r report.html
