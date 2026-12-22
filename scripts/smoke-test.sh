#!/bin/bash

PORT=${1:-8083}
URL="http://127.0.0.1:$PORT"

echo "================================"
echo "SecureFlow Smoke Test"
echo "================================"

echo "Testing $URL"

BODY=$(mktemp) || exit 1
trap 'rm -f "$BODY"' EXIT

STATUS=$(curl -sS --max-time 10 -o "$BODY" \
    -w "%{http_code}" "$URL") || {
    echo "FAIL: Website unreachable"
    exit 1
}

if [ "$STATUS" = "200" ]; then
    echo "PASS: HTTP status 200"
else
    echo "FAIL: HTTP status $STATUS"
    exit 1
fi

if grep -Fq "SecureFlow" "$BODY"; then
    echo "PASS: Application found"
else
    echo "FAIL: Application missing"
    exit 1
fi

if grep -Fq '>Version 2.1</p>' "$BODY"; then
    echo "PASS: Correct version deployed"
else
    echo "FAIL: Incorrect version"
    exit 1
fi

COUNT=$(grep -oi '<h1' "$BODY" | wc -l)

if [ "$COUNT" -eq 1 ]; then
    echo "PASS: Single application heading"
else
    echo "FAIL: Missing or duplicate heading"
    exit 1
fi

echo "================================"
echo "ALL SMOKE TESTS PASSED"
echo "================================"

exit 0
