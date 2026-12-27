#!/bin/bash
# Overleaf Railway entrypoint (web service).
#
# 1. Compose the MongoDB connection strings and Redis settings
#    from the auto-wired companion references. Web reads
#    MONGO_URL / REDIS_HOST / REDIS_PASSWORD; the history
#    service reads OVERLEAF_MONGO_URL / OVERLEAF_REDIS_HOST /
#    OVERLEAF_REDIS_PASS (server-ce config) — set both spellings.
# 2. Derive OVERLEAF_SITE_URL from the live Railway public
#    domain unless the deployer set it explicitly (custom
#    domain), so invite links point at the real https origin.
# 3. Mark forwarded proto https (Railway's edge terminates
#    TLS; nginx itself sees plain http). Nginx stays on its
#    fixed port 80 and the Railway domain's target port is
#    pinned to 80: Railway injects PORT=8080, but 8080 is
#    already taken inside this image by the clsi output
#    nginx, so moving the web nginx there makes it lose the
#    default-server slot and every request 404s from
#    clsi-nginx (proven on e2e).
# 4. Seed the first admin in the background (no-op once one
#    exists), then hand over to upstream's phusion my_init,
#    which starts nginx + all Overleaf runit services.
set -u

export OVERLEAF_MONGO_URL="mongodb://overleaf:${MONGO_PASSWORD:-}@${MONGO_HOST:-mongo}:27017/sharelatex?authSource=admin&replicaSet=overleaf"
export MONGO_URL="$OVERLEAF_MONGO_URL"
export REDIS_HOST="${REDIS_HOST:-redis}"
export OVERLEAF_REDIS_HOST="$REDIS_HOST"
export OVERLEAF_REDIS_PASS="${REDIS_PASSWORD:-}"

if [ -z "${OVERLEAF_SITE_URL:-}" ] && [ -n "${RAILWAY_PUBLIC_DOMAIN:-}" ]; then
  export OVERLEAF_SITE_URL="https://${RAILWAY_PUBLIC_DOMAIN}"
fi

NGINX_CONF=/etc/nginx/sites-enabled/overleaf.conf
if [ -f "$NGINX_CONF" ]; then
  sed -i 's/proxy_set_header X-Forwarded-Proto $scheme;/proxy_set_header X-Forwarded-Proto https;/' "$NGINX_CONF"
fi

# Wait for the companions to accept TCP before my_init runs its
# DB-access check (500_check_db_access.sh aborts init on failure,
# and on a simultaneous first install private DNS + Mongo
# replica-set initiation lag behind this container).
wait_for() {
  local host="$1" port="$2" deadline=$((SECONDS + 280))
  while ! (exec 3<>"/dev/tcp/${host}/${port}") 2>/dev/null; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      echo "entrypoint: ${host}:${port} still unreachable after 280s, continuing anyway"
      return
    fi
    sleep 2
  done
  exec 3>&- 3<&-
  echo "entrypoint: ${host}:${port} reachable"
}
wait_for "${MONGO_HOST:-mongo}" 27017
wait_for "${REDIS_HOST}" 6379

# Seed admin once the web service answers; runs detached so a
# slow first boot never blocks my_init. Logs to container stdout.
if [ -n "${ADMIN_PASSWORD:-}" ]; then
  (node /railway-seed-admin.mjs 2>&1 | sed 's/^/[seed-admin] /') &
fi

echo "entrypoint: ADMIN_PASSWORD sha256=$(printf %s "${ADMIN_PASSWORD:-}" | sha256sum | cut -c1-8) len=${#ADMIN_PASSWORD}"
exec "$@"
