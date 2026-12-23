#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

IMAGE="ghcr.io/gitleaks/gitleaks:v8.30.1@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f"

if [[ "${GITHUB_ACTIONS:-}" == "true" ]]; then
    DOCKER=(docker)
else
    DOCKER=(sudo docker)
fi

echo "================================"
echo "SecureFlow Secret Scanning"
echo "================================"

if [[ "$(git rev-parse --is-shallow-repository)" == "true" ]]; then
    echo "ERROR: Full Git history is required."
    exit 2
fi

"${DOCKER[@]}" run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/repo:ro" \
    "$IMAGE" \
    git /repo \
    --log-opts="--all" \
    --redact=100 \
    --exit-code 1

echo "================================"
echo "PASS: No secrets detected"
echo "================================"
