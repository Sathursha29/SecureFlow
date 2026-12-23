#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $UID != 0 ]] || { echo 'Run without sudo'; exit 2; }
umask 077
export SF_UID="$UID" SF_GID="$(id -g)" SF_ALERT_DIR="$HOME/.local/share/secureflow-alerts"
mkdir -p "$SF_ALERT_DIR"
chmod 700 "$SF_ALERT_DIR"
dc() {
    sudo --preserve-env=SF_UID,SF_GID,SF_ALERT_DIR docker compose -p secureflow-monitoring         -f compose.monitoring.yaml -f compose.alerts.yaml "$@"
}
start() {
    dc run --rm --no-deps --entrypoint /bin/amtool alertmanager check-config /run/sf/alertmanager.yml
    dc up -d --no-deps --force-recreate alertmanager
}
verify() {
    python3 scripts/alert-tools.py check
    bash scripts/monitoring.sh check
}
case ${1:-up} in
  up)
    [[ -f "$SF_ALERT_DIR/alertmanager.yml" ]] || cp monitoring/alerts/alertmanager.yml "$SF_ALERT_DIR/"
    dc run --rm --no-deps -w /etc/prometheus/alerts --entrypoint /bin/promtool prometheus test rules tests.yml
    dc run --rm --no-deps --entrypoint /bin/promtool prometheus check config /etc/prometheus/prometheus.yml
    start
    dc up -d --no-deps --force-recreate prometheus
    verify ;;
  telegram)
    python3 scripts/alert-tools.py pair
    start
    verify ;;
  check) verify ;;
  test)
    [[ -s "$SF_ALERT_DIR/token" ]] || { echo 'Pair Telegram first'; exit 2; }
    python3 scripts/alert-tools.py check
    python3 scripts/alert-tools.py test ;;
  local)
    cp monitoring/alerts/alertmanager.yml "$SF_ALERT_DIR/"
    start
    rm -f "$SF_ALERT_DIR/token" ;;
  down) dc rm -sf alertmanager ;;
  *) echo "Usage: $0 up|telegram|check|test|local|down"; exit 2 ;;
esac
