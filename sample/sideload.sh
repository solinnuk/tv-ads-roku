#!/usr/bin/env bash
# Side-loads sample/out/harness.zip onto a Roku in developer mode.
# Usage: ROKU=192.168.1.50 ROKU_DEV_PASSWORD=... sample/sideload.sh
set -euo pipefail
: "${ROKU:?set ROKU to the device IP}"
: "${ROKU_DEV_PASSWORD:?set ROKU_DEV_PASSWORD to the developer-mode password}"
zip="$(dirname "$0")/out/harness.zip"
out=$(curl -sS --digest -u "rokudev:${ROKU_DEV_PASSWORD}" \
  -F "mysubmit=Install" -F "archive=@${zip}" "http://${ROKU}/plugin_install")
if grep -qiE "Install Success|Identical to previous version" <<<"$out"; then
  echo "Installed on ${ROKU}"
else
  echo "$out" | sed -n 's/.*<font color="red">\(.*\)<\/font>.*/\1/p'
  echo "Install failed" >&2
  exit 1
fi
