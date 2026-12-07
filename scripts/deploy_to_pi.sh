#!/bin/zsh
# Sync code to the Pi, build in release mode there, and (re)start the systemd service.
# Cloudflared on the Pi already tunnels the public domains to 127.0.0.1:8080.
set -euo pipefail

HOST=piroy
APP_DIR='~/apps/celeb_shortest_distance'
SERVICE=celeb_app

SCRIPT_DIR=${0:A:h}

echo "==> Syncing code to $HOST"
zsh "$SCRIPT_DIR/move_to_pi.sh"

echo "==> Building release on $HOST"
ssh "$HOST" "cd $APP_DIR && ~/.cargo/bin/cargo build --release"

echo "==> Installing and restarting $SERVICE service"
ssh "$HOST" "
  set -e
  cd $APP_DIR
  if ! cmp -s deploy/$SERVICE.service /etc/systemd/system/$SERVICE.service; then
    sudo install -m 644 deploy/$SERVICE.service /etc/systemd/system/$SERVICE.service
    sudo systemctl daemon-reload
  fi
  sudo systemctl enable --quiet $SERVICE
  sudo systemctl restart $SERVICE
"

echo "==> Waiting for app to respond"
ssh "$HOST" '
  for i in $(seq 1 60); do
    if curl -sf -o /dev/null http://127.0.0.1:8080/; then echo "App is up."; exit 0; fi
    sleep 2
  done
  echo "App did not come up. Recent logs:"
  sudo journalctl -u '"$SERVICE"' --no-pager -n 30
  exit 1
'
