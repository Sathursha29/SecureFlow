#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lab=(bash scripts/rollback-lab.sh)
base=secureflow-web:v2.2-iac
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sudo docker image inspect "$base" >/dev/null
build() {
    printf '%s\n' "$2" > "$tmp/index.html"
    printf 'FROM %s\nCOPY index.html /usr/share/nginx/html/index.html\n' "$base" > "$tmp/Dockerfile"
    sudo docker build -t "secureflow-lab-8091:$1" "$tmp"
}
build wrong-version '<h1>SecureFlow</h1><p>Version 9.9</p>'
build unhealthy '<h1>Maintenance</h1>'
"${lab[@]}" status
before=$(sudo docker inspect -f '{{.Id}} {{.Image}}' secureflow-lab-8091)
test_case() {
    local result=0 after
    "${lab[@]}" deploy "secureflow-lab-8091:$1" > "$tmp/log" 2>&1 || result=$?
    cat "$tmp/log"
    [[ $result == 1 ]] && grep -Fq "$2" "$tmp/log" && grep -q '^ROLLBACK VERIFIED ' "$tmp/log" || {
        echo "FAIL: unexpected result for $1 ($result)" >&2; exit 1;
    }
    after=$(sudo docker inspect -f '{{.Id}} {{.Image}}' secureflow-lab-8091)
    [[ $after == "$before" ]] || { echo "Recovery identity mismatch"; exit 1; }
    echo "PASS: $1 restored original container and image"
}
test_case wrong-version 'FAIL: Incorrect version'
test_case unhealthy 'HEALTH FAIL'
"${lab[@]}" status
echo "PASS: BOTH ROLLBACK TESTS"
