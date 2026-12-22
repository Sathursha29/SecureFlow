#!/usr/bin/env bash
# Deploy a separate preview of the image used by secureflow-ghcr.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=ghcr.io/sathursha29/secureflow-web
compose=(sudo --preserve-env=SECUREFLOW_IMAGE docker compose -p secureflow-preview -f compose.ghcr.yaml)
if [[ ${1:-} == down ]]; then
    # Only used for Compose interpolation. No pull or build during teardown.
    export SECUREFLOW_IMAGE="$repo:unused"
    "${compose[@]}" down
    exit 0
fi
[[ -r scripts/smoke-test.sh ]] || { echo 'Missing scripts/smoke-test.sh' >&2; exit 2; }
if [[ $# == 0 ]]; then
    source_id=$(sudo docker container inspect -f '{{.Image}}' secureflow-ghcr)
    refs=$(sudo docker image inspect -f '{{range .RepoDigests}}{{println .}}{{end}}' "$source_id")
    SECUREFLOW_IMAGE=''
    while IFS= read -r ref; do
        if [[ $ref == "$repo"@sha256:* ]]; then SECUREFLOW_IMAGE=$ref; break; fi
    done <<< "$refs"
else
    SECUREFLOW_IMAGE=$1
fi
if [[ $SECUREFLOW_IMAGE != "$repo"@* || ! ${SECUREFLOW_IMAGE#*@} =~ ^sha256:[a-f0-9]{64}$ ]]; then
    echo "Expected $repo@sha256:<64 lowercase hex characters>. Check RepoDigests." >&2
    exit 2
fi
export SECUREFLOW_IMAGE
echo "Deploying $SECUREFLOW_IMAGE"
"${compose[@]}" config -q
sudo docker pull "$SECUREFLOW_IMAGE"
expected=$(sudo docker image inspect -f '{{.Id}}' "$SECUREFLOW_IMAGE")
if [[ -n ${source_id:-} && $expected != "$source_id" ]]; then
    echo 'Resolved image differs from the source container.' >&2
    exit 1
fi
if ! "${compose[@]}" up -d --no-build --pull never --wait --wait-timeout 60; then
    "${compose[@]}" logs --tail 15 web >&2 || true
    exit 1
fi
cid=$("${compose[@]}" ps -q web)
actual=$(sudo docker container inspect -f '{{.Image}}' "$cid")
[[ -n $actual && $actual == "$expected" ]] || { echo 'Preview image mismatch' >&2; exit 1; }
echo "PASS: Preview image ID $actual"
bash scripts/smoke-test.sh 8089
echo 'PASS: Preview ready at http://127.0.0.1:8089/'
