#!/usr/bin/env bash
# Adds the Eduspark site to an EXISTING Caddy setup without touching the other sites.
# Run ON the server as root, after the domain's DNS points to this server:
#   bash caddy-enable.sh                     (DOMAIN=... PORT=... to change)
#   DRY_RUN=1 bash caddy-enable.sh           (checks the new config, changes nothing)
# It backs up the Caddyfile first, validates, reloads gracefully, and restores the old file if anything fails.
set -euo pipefail
DOMAIN="${DOMAIN:-edusparkadmissions.in}"
PORT="${PORT:-8120}"
CF=/etc/caddy/Caddyfile
[ "$(id -u)" -eq 0 ] || { echo "Run as root"; exit 1; }
[ -f "$CF" ] || { echo "No $CF found. Is Caddy installed?"; exit 1; }

if grep -qE "^[^#]*${DOMAIN//./\\.}" "$CF"; then echo "$DOMAIN is already in $CF, nothing to do."; exit 0; fi

NEW="$(mktemp)"
cp "$CF" "$NEW"
cat >> "$NEW" <<EOF

# Eduspark website (added by deploy/caddy-enable.sh)
www.${DOMAIN} {
	redir https://${DOMAIN}{uri} permanent
}

${DOMAIN} {
	encode gzip zstd
	reverse_proxy 127.0.0.1:${PORT}
	header {
		Strict-Transport-Security "max-age=31536000"
		X-Content-Type-Options "nosniff"
		Referrer-Policy "strict-origin-when-cross-origin"
		-Server
	}
}
EOF
caddy validate --config "$NEW" --adapter caddyfile >/dev/null 2>&1 || { caddy validate --config "$NEW" --adapter caddyfile; echo "New config is not valid. Nothing was changed."; rm -f "$NEW"; exit 1; }
if [ "${DRY_RUN:-}" = "1" ]; then echo "Dry run OK: the new config is valid. Nothing was changed."; rm -f "$NEW"; exit 0; fi

BACKUP="$CF.backup-before-eduspark-$(date +%Y%m%d-%H%M%S)"
cp -p "$CF" "$BACKUP"
cp "$NEW" "$CF"; rm -f "$NEW"
if caddy validate --config "$CF" --adapter caddyfile >/dev/null 2>&1 && systemctl reload caddy; then
  echo "Enabled. Backup of the old config: $BACKUP"
else
  cp -p "$BACKUP" "$CF"; systemctl reload caddy || true
  echo "FAILED. The old config was restored from $BACKUP."; exit 1
fi
