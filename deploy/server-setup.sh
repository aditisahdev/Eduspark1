#!/usr/bin/env bash
# One-time setup of the Eduspark service on a server that may already run other sites.
# Run ON the server as root:   bash server-setup.sh
# It ONLY adds: a system user, /opt/eduspark, /etc/eduspark.env, and the eduspark systemd service.
# It does NOT install or change Node/Caddy/nginx, the firewall, or any existing site.
# Settings (optional env vars): PORT=8120  ADMIN_EMAIL=you@example.com  ADMIN_PASSWORD=...  NODE_BIN=/path/to/node22
set -euo pipefail
PORT="${PORT:-8120}"
ADMIN_EMAIL="${ADMIN_EMAIL:-admin@edusparkadmissions.in}"
APP_DIR=/opt/eduspark
ENV_FILE=/etc/eduspark.env
[ "$(id -u)" -eq 0 ] || { echo "Run as root"; exit 1; }

# find a Node new enough for node:sqlite (22.5+)
ok_node() { [ -x "$1" ] && "$1" -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>22||(a===22&&b>=5)?0:1)' 2>/dev/null; }
NODE=""
for c in "${NODE_BIN:-}" /opt/node22/bin/node /usr/local/bin/node /usr/bin/node; do [ -n "$c" ] && ok_node "$c" && { NODE="$c"; break; }; done
[ -n "$NODE" ] || { echo "No Node 22.5+ found. Install Node 22 first (or set NODE_BIN=/path/to/node). Nothing was changed."; exit 1; }
echo "Using $NODE ($("$NODE" -v))"

if ss -ltnH "sport = :${PORT}" | grep -q .; then echo "Port ${PORT} is already in use. Pick another with PORT=... Nothing was changed."; exit 1; fi

id eduspark >/dev/null 2>&1 || useradd --system --home "$APP_DIR" --shell /usr/sbin/nologin eduspark
mkdir -p "$APP_DIR/data" && chown -R eduspark:eduspark "$APP_DIR"

NEW_PASSWORD=""
if [ ! -f "$ENV_FILE" ]; then
  NEW_PASSWORD="${ADMIN_PASSWORD:-$(head -c 18 /dev/urandom | base64 | tr -d '/+=' | cut -c1-16)}"
  ( umask 077; printf 'PORT=%s\nHOST=127.0.0.1\nADMIN_EMAIL=%s\nADMIN_PASSWORD=%s\n' "$PORT" "$ADMIN_EMAIL" "$NEW_PASSWORD" > "$ENV_FILE" )
  chown root:eduspark "$ENV_FILE"; chmod 640 "$ENV_FILE"
else echo "$ENV_FILE already exists, keeping it"; fi

cat > /etc/systemd/system/eduspark.service <<EOF
[Unit]
Description=Eduspark website and admin panel
After=network.target

[Service]
Type=simple
User=eduspark
Group=eduspark
WorkingDirectory=${APP_DIR}
EnvironmentFile=${ENV_FILE}
ExecStart=${NODE} ${APP_DIR}/server.js
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full
ReadWritePaths=${APP_DIR}/data

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable eduspark >/dev/null
echo
echo "Service created. Next: copy the website with deploy/push.sh (it starts the service),"
echo "then make the domain public with deploy/caddy-enable.sh once DNS points here."
[ -n "$NEW_PASSWORD" ] && printf '\nAdmin login (shown once, also in %s):\n  Email:    %s\n  Password: %s\n' "$ENV_FILE" "$ADMIN_EMAIL" "$NEW_PASSWORD"
exit 0
