# Redis 7.4 companion for the Overleaf Railway template.
#
# Sessions, realtime pub/sub, document-updater queues and locks.
# AOF persistence on the /data volume (upstream toolkit sets
# REDIS_AOF_PERSISTENCE=true) and requirepass auth: the password
# is the only variable (${{secret(32)}}), referenced by the web
# service as ${{redis.REDIS_PASSWORD}} and passed to redis-server
# by the entrypoint so it never lands in the image.
#
# Digest-only FROM (no tag) for the Railpack reason in the root
# Dockerfile. Pin is redis:7.4.12-bookworm, matching upstream
# toolkit's REDIS_IMAGE=redis:7.4.
FROM redis@sha256:19f8c410eb398a34e767a57c9fd37cb9fb6e8c7b34439db8e8b856d861c10669

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/overleaf"

COPY --chmod=755 entrypoint.sh /railway-entrypoint.sh

EXPOSE 6379
ENTRYPOINT ["/railway-entrypoint.sh"]
