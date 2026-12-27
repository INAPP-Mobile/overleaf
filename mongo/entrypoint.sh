#!/bin/bash
# MongoDB companion entrypoint.
#
# 1. KeyFile: MongoDB refuses auth + replica set without one
#    for internal member authentication (proven on first e2e
#    deploy: "security.keyFile is required when authorization
#    is enabled with replica sets"). Derive it from the
#    generated root password on the data volume: secret(32) is
#    alphanumeric, a valid keyFile body, and the file persists
#    with the data it protects. Permissions must be 400 and
#    owner mongodb or mongod rejects it.
# 2. Replica-set initiation: the official entrypoint's initdb
#    temp server runs WITHOUT replication enabled, so an
#    rs.initiate() in /docker-entrypoint-initdb.d fails there
#    ("This node was not started with replication enabled",
#    proven on e2e). Initiate from a background loop against
#    the final server instead — idempotent, runs every boot,
#    member host is this service's Railway private domain so
#    the Overleaf web service can resolve the advertised host.
# 3. Hand over to the official entrypoint, which creates the
#    root user on an empty volume and drops to mongodb.
set -eu
KEYFILE=/data/db/.keyfile
mkdir -p /data/db
if [ ! -f "$KEYFILE" ]; then
  printf '%s' "${MONGO_INITDB_ROOT_PASSWORD:-overleaf}" > "$KEYFILE"
fi
chmod 400 "$KEYFILE"
chown mongodb:mongodb "$KEYFILE" 2>/dev/null || true

(
  for i in $(seq 1 120); do
    if mongosh --quiet \
        -u "${MONGO_INITDB_ROOT_USERNAME:-overleaf}" \
        -p "${MONGO_INITDB_ROOT_PASSWORD:-overleaf}" \
        --authenticationDatabase admin \
        --eval '
          try {
            const s = rs.status();
            print("replica set " + s.set + " myState=" + s.myState);
            if (s.myState === 1) quit(0); else quit(2);
          } catch (e) {
            const host = process.env.RAILWAY_PRIVATE_DOMAIN || "mongo";
            print("initiating replica set overleaf, member " + host + ":27017");
            try {
              printjson(rs.initiate({ _id: "overleaf", members: [{ _id: 0, host: host + ":27017" }] }));
            } catch (e2) {
              print("initiate failed: " + e2);
            }
            quit(2);
          }'; then
      echo "[replica-init] primary ready"
      exit 0
    fi
    sleep 5
  done
  echo "[replica-init] gave up after 10 minutes"
) &

# --ipv6: Railway private networking is IPv6; without it mongod
# listens on 0.0.0.0 only and companion connects hang (e2e).
exec docker-entrypoint.sh mongod --replSet overleaf --bind_ip_all --ipv6 --keyFile "$KEYFILE"
