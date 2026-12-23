#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=secureflow-patched-hardened-1
compose() {
    sudo --preserve-env=APP_NETWORK,SF_TARGETS docker compose -p secureflow-monitoring -f compose.monitoring.yaml "$@"
}
check() {
    python3 scripts/check-monitoring.py
    bash scripts/smoke-test.sh 8087
}
case ${1:-} in
  up)
    bash scripts/smoke-test.sh 8087
    nets=$(sudo docker inspect -f '{{range $key, $value := .NetworkSettings.Networks}}{{println $key}}{{end}}' "$app")
    net=${APP_NETWORK:-$nets}
    if [[ -z $net || $net == *$'\n'* ]] || ! grep -Fxq -- "$net" <<< "$nets"; then
        echo "Set APP_NETWORK to one of these application networks: $nets" >&2
        exit 2
    fi
    echo "Monitoring via $net"
    export APP_NETWORK="$net"
    [[ -e /sys/fs/cgroup/cgroup.controllers ]] || { echo 'Requires cgroup v2'; exit 1; }
    SF_TARGETS=$(sudo docker ps --no-trunc --format '{{.Names}}={{.ID}}' |
       grep -E '^secureflow-(patched-hardened-1|hardened-hardened-1|current-1|previous-1|lab-8091|ghcr|preview-web-1)=' | paste -sd ' ' -)
    export SF_TARGETS
    grep -q "$app=" <<<"$SF_TARGETS" || { echo 'Patched container missing'; exit 1; }
    compose config -q
    compose pull resources
    compose run --rm --no-deps --entrypoint /bin/promtool prometheus check config /etc/prometheus/prometheus.yml
    compose up -d --force-recreate
    compose ps
    check ;;
  check) check ;;
  logs) compose logs --tail 35 ;;
  down) compose down ;;
  *) echo "Usage: $0 up|check|logs|down" >&2; exit 2 ;;
esac
