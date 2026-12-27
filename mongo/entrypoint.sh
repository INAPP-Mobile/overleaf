#!/bin/bash
# MongoDB refuses auth + replica set without a keyFile for
# internal member authentication (proven on first e2e deploy:
# "security.keyFile is required when authorization is enabled
# with replica sets"). Derive it from the generated root
# password on the data volume: secret(32) is alphanumeric, a
# valid keyFile body, and the file persists with the data it
# protects. Permissions must be 400 and owner mongodb or mongod
# rejects it. Then hand over to the official entrypoint, which
# creates the root user and runs /docker-entrypoint-initdb.d
# (replica-set initiation) on an empty volume.
set -eu
KEYFILE=/data/db/.keyfile
mkdir -p /data/db
if [ ! -f "$KEYFILE" ]; then
  printf '%s' "${MONGO_INITDB_ROOT_PASSWORD:-overleaf}" > "$KEYFILE"
fi
chmod 400 "$KEYFILE"
chown mongodb:mongodb "$KEYFILE" 2>/dev/null || true
exec docker-entrypoint.sh mongod --replSet overleaf --bind_ip_all --keyFile "$KEYFILE"
