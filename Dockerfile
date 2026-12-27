# Overleaf Community Edition — Railway wrapper (web service)
#
# Upstream: overleaf/overleaf (AGPL-3.0), 18k+ GitHub stars.
# Collaborative LaTeX editor: real-time co-editing, PDF compile
# with a full TeX Live, project history, templates.
#
# Pin: digest of upstream's official `sharelatex/sharelatex:6.4.2`
# image. Digest-only FROM (no tag): Railpack fails to detect a
# Dockerfile whose FROM carries both a tag and a digest, so the
# digest-only form is required for redeploys to keep building
# (proven 2026-11-05, TimeTagger).
#
# Why this wrapper exists:
# - Upstream nginx listens on a fixed port 80. Railway injects
#   PORT=8080, but 8080 is taken inside this image by the clsi
#   output nginx — moving the web nginx there loses the
#   default-server slot and the edge 404s from clsi-nginx
#   (proven on e2e). The template domain's target port is
#   pinned to 80 instead, and the healthcheck probes /login
#   on that port.
# - MongoDB and Redis run as companion services (see mongo/ and
#   redis/). The entrypoint composes OVERLEAF_MONGO_URL /
#   MONGO_URL and the Redis host/password pairs in shell from
#   single-ref variables (MONGO_HOST / MONGO_PASSWORD /
#   REDIS_HOST / REDIS_PASSWORD); composing several ${{...}}
#   refs inside one variable value is unreliable. Mongo runs as
#   a single-node replica set (upstream requirement) with root
#   auth; Redis requires a password and persists with AOF.
# - OVERLEAF_SITE_URL is derived from RAILWAY_PUBLIC_DOMAIN and
#   secure cookies are on: Railway terminates TLS at its edge,
#   so invite links and cookies must use the https origin.
# - First admin is seeded by the entrypoint (seed-admin.mjs)
#   through upstream's own /launchpad/register_admin endpoint
#   as admin@overleaf.local with the generated ADMIN_PASSWORD,
#   so the public launchpad is closed before anyone else can
#   claim it. Read ADMIN_PASSWORD from this service's Variables
#   tab and log in. It is a no-op once an admin exists.
# - Data (project files, compiles, history) lives on the
#   /var/lib/overleaf volume. The image's init runs as root and
#   drops to www-data per service, matching Railway's
#   root-owned volume mounts.
# - Healthcheck is GET /login (unauthenticated 200 once the web
#   service is up). First boot starts ~10 runit services plus
#   Mongo replica-set initiation, so
#   RAILWAY_HEALTHCHECK_TIMEOUT_SEC=1800 rides along as a
#   service variable (healthcheckTimeout does not serialize
#   into templates — proven 2026-12-26, Horilla).
#
# Memory: the all-in-one image runs web, realtime, clsi
# (LaTeX compile), docstore, filestore, history and more.
# Hobby plan or above; give this service ~2 GB. Compiles are
# CPU-heavy — that is the workload working as intended.

# sharelatex/sharelatex:6.4.2
FROM sharelatex/sharelatex@sha256:80daffc72be5e5291797556a371d68f843fd2e7c81f116c2cda52ab6dd420164

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/overleaf"

# Baked defaults (literals would land on the deploy form as
# required fields; only ${{...}} expressions carry into
# template defaults). Values mirror upstream's toolkit
# config-seed variables.env.
ENV OVERLEAF_APP_NAME="Overleaf Community Edition" \
    ENABLED_LINKED_FILE_TYPES=project_file,project_output_file \
    ENABLE_CONVERSIONS=true \
    EMAIL_CONFIRMATION_DISABLED=true \
    OVERLEAF_SECURE_COOKIE=true \
    ADMIN_EMAIL=admin@overleaf.local

COPY --chmod=755 entrypoint.sh /railway-entrypoint.sh
COPY seed-admin.mjs /railway-seed-admin.mjs

USER root
EXPOSE 80
ENTRYPOINT ["/railway-entrypoint.sh"]
CMD ["/sbin/my_init"]
