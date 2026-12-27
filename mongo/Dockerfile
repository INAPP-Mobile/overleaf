# MongoDB 8.0 companion for the Overleaf Railway template.
#
# Upstream requires a single-node replica set named "overleaf"
# (toolkit bin/up initiates it; transactions/change streams in
# the history service depend on it). The init script in
# /docker-entrypoint-initdb.d initiates it on first boot with
# the member host set to this service's Railway private domain,
# which both Mongo itself and the Overleaf web service resolve
# over private networking.
#
# Root auth is on: MONGO_INITDB_ROOT_USERNAME is baked to
# "overleaf" and the password is the only variable
# (${{secret(32)}}), referenced by the web service as
# ${{mongo.MONGO_INITDB_ROOT_PASSWORD}}. The official image
# only applies these on an empty data volume — rotating the
# password later does not change the stored credential.
#
# Digest-only FROM (no tag) for the Railpack reason in the root
# Dockerfile. Pin is mongo:8.0.40-noble, matching upstream
# toolkit's MONGO_VERSION=8.0.
FROM mongo@sha256:6fe1fa3359df93c70add59458a3b799dfb9bed3354909ce77d8026227986248e

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/overleaf"

ENV MONGO_INITDB_ROOT_USERNAME=overleaf \
    MONGO_INITDB_DATABASE=sharelatex

COPY init-replica-set.js /docker-entrypoint-initdb.d/init-replica-set.js
COPY --chmod=755 entrypoint.sh /railway-entrypoint.sh

EXPOSE 27017
ENTRYPOINT ["/railway-entrypoint.sh"]
