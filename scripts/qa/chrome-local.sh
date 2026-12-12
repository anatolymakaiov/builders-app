#!/bin/sh
set -eu
# Flutter uses a fresh profile. No service other than loopback is needed.
exec "$STROYKA_QA_CHROME_BINARY" \
  '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1' \
  --no-proxy-server --disable-background-networking "$@"
