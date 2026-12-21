#!/usr/bin/env bash
# scan.sh [service...]: scan, write an SBOM, then let the gate decide.
source "$(dirname "$0")/lib.sh"
[[ $# -gt 0 ]] || set -- "${SERVICES[@]}"
mkdir -p reports

trivy() { "$ENGINE" run --rm -v "$PWD:/repo" -w /repo -v trivy-cache:/root/.cache "$TRIVY" --quiet "$@"; }

for svc in "$@"; do
  # Start clean: a stale report must never stand in for a scan that failed.
  dir=reports/scan-$svc
  rm -rf "$dir" && mkdir -p "$dir"

  say "$svc: secrets (Gitleaks)"
  # A checkout has history to search; a plain folder does not.
  mode=dir; [[ -d .git ]] && mode=git
  "$ENGINE" run --rm -v "$PWD:/repo" -w /repo -e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory \
    -e GIT_CONFIG_VALUE_0=/repo "$GITLEAKS" "$mode" . --no-banner --redact --exit-code 0 \
    --report-path "$dir/gitleaks-repo.json"

  say "$svc: image vulnerabilities and SBOM (Trivy)"
  # Scanning an exported file means the scanner never gets the Docker socket (= root).
  "$ENGINE" save -o "$dir/image.tar" "$(image_for "$svc")"
  trivy image --input "$dir/image.tar" --scanners vuln --format json --output "$dir/trivy-image.json"
  trivy image --input "$dir/image.tar" --format cyclonedx --output "$dir/sbom.cdx.json"
  rm "$dir/image.tar"
  trivy config --format json --output "$dir/trivy-config.json" "apps/$svc"

  if [[ -n ${SNYK_TOKEN:-} ]]; then
    say "$svc: dependencies (Snyk)"
    # Exit 1 = vulnerabilities found (the gate judges them); 2 and above = the scan broke.
    # npm: the frontend has only build tools, which Snyk skips by default ("0 dependencies").
    # They run in CI and produce the shipped files, so they count.
    args=(); [[ -f apps/$svc/package.json ]] && args=(--dev)
    rc=0
    (cd "apps/$svc" && snyk test ${args[@]+"${args[@]}"} --json-file-output="../../$dir/snyk-deps.json" >/dev/null) || rc=$?
    [[ $rc -le 1 ]] || { echo "Snyk failed with exit code $rc" >&2; exit "$rc"; }
  else
    echo "Snyk SKIPPED: set SNYK_TOKEN to enable it."
  fi

  say "$svc: gate"
  opskit gate "$dir"
done
