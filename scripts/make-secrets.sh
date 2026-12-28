#!/usr/bin/env bash
# F06: create the local secret files Compose mounts under /run/secrets.
# New random values every time a file is missing; existing files are kept.
# Rotation = delete the file, run this again, then recreate the service that uses it.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .secrets && chmod 700 .secrets     # only you can open the folder on this Mac

for name in postgres_password api_db_password worker_db_password \
            redis_api_password redis_worker_password; do
  file=".secrets/$name"
  if [ -s "$file" ]; then
    echo "kept     $file"
  else
    # 48 hex characters (192 random bits): safe in any config format. One command,
    # no pipe, so nothing can cut it short and leave an empty file.
    openssl rand -hex 24 > "$file"
    chmod 644 "$file"                       # readable by the non-root app user in the container
    [ -s "$file" ] || { echo "failed to write $file"; exit 1; }
    echo "created  $file"
  fi
done
