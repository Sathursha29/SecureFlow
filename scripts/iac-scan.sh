#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

IMAGE="aquasec/trivy:0.77.0"
TARGET="website/Dockerfile.patched"

if [[ "${GITHUB_ACTIONS:-}" == "true" ]]; then
    DOCKER=(docker)
else
    DOCKER=(sudo docker)
fi

echo "================================"
echo "SecureFlow IaC Security Scan"
echo "================================"
echo "Scanning: $TARGET"

if [[ ! -s "$TARGET" ]]; then
    echo "ERROR: Dockerfile missing or empty"
    exit 2
fi

"${DOCKER[@]}" run --rm \
    -v "$HOME/.cache/trivy:/root/.cache/trivy" \
    -v "$PWD/$TARGET:/scan/Dockerfile:ro" \
    "$IMAGE" config \
    --severity LOW,MEDIUM,HIGH,CRITICAL \
    --exit-code 10 \
    /scan

echo "================================"
echo "PASS: No misconfigurations detected"
echo "================================"
