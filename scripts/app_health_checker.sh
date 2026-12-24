#!/usr/bin/env bash

URL="${1:-https://wisecow.localhost:8443}"

STATUS=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL")

if [ "$STATUS" -ge 200 ] && [ "$STATUS" -lt 400 ]; then
    echo "Application is UP (URL: $URL | HTTP Status: $STATUS)"
    exit 0
else
    echo "Application is DOWN (URL: $URL | HTTP Status: $STATUS)"
    exit 1
fi
