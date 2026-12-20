#!/usr/bin/env bash
# Checks an APK before it ships: no sensitive permissions, and, when
# EXPECTED_CERT_SHA256 is set, signed with the real release key.
set -euo pipefail
apk=$1
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 | sort -V | tail -1)

# Vibration is the whole point. Apps define the other one themselves, and it
# grants access to nothing.
permissions=$("$tools/aapt2" dump permissions "$apk" | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p")
unexpected=$(grep -vE '^android\.permission\.VIBRATE$|DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION$' <<< "$permissions" || true)
if [[ -n "$unexpected" ]]; then
  echo "Unexpected permissions. Zipplepop promises to need only vibration:"
  echo "$unexpected"
  exit 1
fi
echo "Permissions: vibration only"

certificate=$("$tools/apksigner" verify --print-certs "$apk" | sed -n 's/.*certificate SHA-256 digest: //p' | head -1)
echo "Signed by: $certificate"
if [[ -n "${EXPECTED_CERT_SHA256:-}" && "$certificate" != "$EXPECTED_CERT_SHA256" ]]; then
  echo "Wrong signing key. Phones would refuse this as an update."
  exit 1
fi
