# Deploy Eduspark on a VPS that already runs other sites

Server: Ubuntu 24.04, `187.127.157.6`. Domain: `edusparkadmissions.in`.
These scripts only ADD the Eduspark service. They never replace the server's Node, Caddy/nginx config or firewall.
Run the commands on **your own computer**, from the project folder.

## 1. One-time service setup
```
ssh root@187.127.157.6 'bash -s' < deploy/server-setup.sh
```
Prints the admin email and password once. Save them. Also stored in `/etc/eduspark.env`.

## 2. Copy the website (repeat after every change)
```
./deploy/push.sh
```
Restarts the service. Never touches the database or the admin password.

## 3. Point the domain (in the Hostinger account that owns the domain)
DNS records: change the **A** record for `@` from `2.57.91.91` to `187.127.157.6`. Leave `www` as is.

## 4. Make it public with HTTPS (after DNS has changed)
```
ssh root@187.127.157.6 'bash -s' < deploy/caddy-enable.sh
```
Adds only the Eduspark site to the existing Caddy config. Backs up the old config, validates, reloads gracefully,
and restores the old config if anything fails. Use `DRY_RUN=1 bash -s` first to only check.

## Useful commands (on the server)
```
systemctl status eduspark        journalctl -u eduspark -n 50        systemctl restart eduspark
ls /opt/eduspark/data/backups    # daily database backups, 14 days
```
Change the admin login: edit `/etc/eduspark.env`, then `systemctl restart eduspark`.

## Before announcing
- Replace the placeholder WhatsApp/phone `919999999999` in `js/main.js` (line 2), then `./deploy/push.sh`.
- Use SSH keys and turn off root password login on the server.
