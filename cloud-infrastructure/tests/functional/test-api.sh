#!/bin/bash
API_URL="${1:-http://localhost}"

echo "Testing $API_URL"
curl -f "$API_URL/health/live" || exit 1
curl -f "$API_URL/posts" || exit 1
echo "✅ Tests passed"
