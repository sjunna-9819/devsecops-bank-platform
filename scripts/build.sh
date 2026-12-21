#!/usr/bin/env bash
# build.sh [service...]: unit tests run inside the image build.
source "$(dirname "$0")/lib.sh"
[[ $# -gt 0 ]] || set -- "${SERVICES[@]}"
for svc in "$@"; do
  say "Building $(image_for "$svc")"
  "$ENGINE" build -t "$(image_for "$svc")" "apps/$svc"
done
