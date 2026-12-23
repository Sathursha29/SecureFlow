#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export SF_UID="$UID" SF_GID="$(id -g)" SF_STATE="$HOME/.local/share/secureflow-grafana"
[[ $UID != 0 ]] || { echo 'Run as your Ubuntu user, without sudo.'; exit 2; }
dc() {
    sudo --preserve-env=SF_UID,SF_GID,SF_STATE docker compose -p secureflow-monitoring \
        -f compose.monitoring.yaml -f compose.grafana.yaml "$@"
}
verify() {
    dc port grafana 3000 | grep -Fxq '127.0.0.1:3000' || { echo "Check the Grafana port"; exit 1; }
    python3 scripts/check-grafana.py
}
case ${1:-up} in
    up)
        umask 077
        mkdir -p "$SF_STATE/data"
        chmod 700 "$SF_STATE" "$SF_STATE/data"
        if [[ ! -s "$SF_STATE/admin-password" ]]; then
            [[ ! -e "$SF_STATE/data/grafana.db" ]] || { echo "Existing DB with missing initial password. Restore your credentials."; exit 1; }
            python3 -c 'import secrets; print(secrets.token_urlsafe(24))' > "$SF_STATE/admin-password"
        fi
        chmod 600 "$SF_STATE/admin-password"
        if ! curl --noproxy '*' -fsS --max-time 5 http://127.0.0.1:9090/-/ready >/dev/null; then
            bash scripts/monitoring.sh up
        fi
        dc config -q
        dc up -d --no-deps grafana
        verify
        ;;
    check) verify ;;
    password) cat "$SF_STATE/admin-password" ;;
    logs) dc logs --tail 35 grafana ;;
    down) dc rm -sf grafana ;;
    *) echo "Use up, check, password, logs or down"; exit 2 ;;
esac
