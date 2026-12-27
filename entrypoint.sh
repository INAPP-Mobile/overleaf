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

# Railway injects PORT=8080; several upstream services read a
# generic PORT and history-v1 then tries to listen on 8080,
# clashing with clsi-nginx and crash-looping (project creation
# 500s, proven on e2e). Nginx is fixed on 80 with the domain
# target port pinned there, so PORT must not leak into my_init.
unset PORT

NGINX_CONF=/etc/nginx/sites-enabled/overleaf.conf
CLSI_NGINX_CONF=/etc/nginx/sites-enabled/clsi-nginx.conf
if [ -f "$NGINX_CONF" ]; then
  sed -i 's/proxy_set_header X-Forwarded-Proto $scheme;/proxy_set_header X-Forwarded-Proto https;/' "$NGINX_CONF"
  # Railway's healthcheck probe targets the injected PORT
  # (8080), where upstream's clsi output nginx is the default
  # server and 404s /login — the deployment never goes healthy
  # (proven on template-path e2e). Move clsi-nginx to 8081
  # (overleaf.conf proxy_pass updated to match) and let the web
  # nginx answer 8080 as default_server alongside its fixed 80.
  # All seds are idempotent across container restarts.
  [ -f "$CLSI_NGINX_CONF" ] && sed -i 's/listen 8080;/listen 8081;/' "$CLSI_NGINX_CONF"
  sed -i 's|proxy_pass http://127.0.0.1:8080;|proxy_pass http://127.0.0.1:8081;|g' "$NGINX_CONF"
  grep -q '8080 default_server' "$NGINX_CONF" || \
    sed -i -E 's/listen[[:space:]]+80;/listen 80;\n\tlisten 8080 default_server;/' "$NGINX_CONF"
fi

# Wait for the companions to accept TCP before my_init runs its
# DB-access check (500_check_db_access.sh aborts init on failure,
# and on a simultaneous first install private DNS + Mongo
# replica-set initiation lag behind this container).
wait_for() {
  # Node net-connect with a hard per-attempt timeout: bash
  # /dev/tcp can hang for minutes on a single attempt against
  # Railway's IPv6 private DNS (proven on e2e).
  local host="$1" port="$2" deadline=$((SECONDS + 280))
  while ! node -e '
    const net = require("net");
    const s = net.connect({ host: process.argv[1], port: +process.argv[2] });
    s.setTimeout(3000);
    s.on("connect", () => { s.end(); process.exit(0); });
    s.on("timeout", () => process.exit(1));
    s.on("error", () => process.exit(1));
  ' "$host" "$port" 2>/dev/null; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      echo "entrypoint: ${host}:${port} still unreachable after 280s, continuing anyway"
      return
    fi
    sleep 2
  done
  echo "entrypoint: ${host}:${port} reachable"
}
wait_for "${MONGO_HOST:-mongo}" 27017
wait_for "${REDIS_HOST}" 6379

# Seed admin once the web service answers; runs detached so a
# slow first boot never blocks my_init. Logs to container stdout.
if [ -n "${ADMIN_PASSWORD:-}" ]; then
  (node /railway-seed-admin.mjs 2>&1 | sed 's/^/[seed-admin] /') &
fi

# Upstream runit services log to /var/log/overleaf/*.log, which
# Railway cannot see. Tail them to stdout so deployment logs
# show web/clsi/history errors instead of silence.
mkdir -p /var/log/overleaf
touch /var/log/overleaf/web.log /var/log/overleaf/clsi.log /var/log/overleaf/history-v1.log
tail -n 0 -F /var/log/overleaf/web.log /var/log/overleaf/clsi.log /var/log/overleaf/history-v1.log 2>/dev/null &

exec "$@"
