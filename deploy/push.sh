#!/usr/bin/env bash
# Copies the website to the server and restarts it. Run on YOUR computer, from anywhere:
#   ./deploy/push.sh                       (uses root@187.127.157.6)
#   ./deploy/push.sh root@187.127.157.6
# Needs: ssh + rsync (both are built into macOS). Asks for the server password once.
set -euo pipefail
SERVER="${1:-root@187.127.157.6}"
cd "$(dirname "$0")/.."

SSH_OPTS="-o ControlMaster=auto -o ControlPath=/tmp/eduspark-ssh-%r@%h-%p -o ControlPersist=120"

echo "==> Copying files to $SERVER"
rsync -az --delete -e "ssh $SSH_OPTS" \
  --include='/admin/***' --include='/assets/***' --include='/css/***' --include='/js/***' \
  --include='/*.html' --include='/server.js' \
  --exclude='*' \
  ./ "$SERVER:/opt/eduspark/"

echo "==> Restarting the website"
ssh $SSH_OPTS "$SERVER" 'chown -R eduspark:eduspark /opt/eduspark && systemctl restart eduspark && sleep 2 && systemctl is-active eduspark && curl -s -o /dev/null -w "local check: HTTP %{http_code}\n" http://127.0.0.1:8120/'
echo "Done."
