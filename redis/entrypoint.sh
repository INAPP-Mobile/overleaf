#!/bin/sh
# Redis with AOF persistence and password auth. The official
# image entrypoint drops to the redis user and chowns /data,
# so hand over to it with the server arguments.
set -u
exec docker-entrypoint.sh redis-server \
  --appendonly yes \
  --requirepass "${REDIS_PASSWORD:-overleaf}"
