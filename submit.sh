#!/usr/bin/env bash
set -eu

response=$(mktemp)
trap 'rm -f "$response"' EXIT
status=$(curl --silent --show-error --output "$response" --write-out '%{http_code}' \
    --form-string "token=$TOKEN" \
    --form-string "email=$EMAIL" \
    --form file=@cov-int.tgz \
    --form-string "version=$VERSION" \
    --form-string "description=$DESCRIPTION" \
    "https://scan.coverity.com/builds?project=$PROJECT")

# Coverity can return a queue rejection with HTTP 200. An accepted build
# can have additional lines of advice after the acknowledgement.
message=$(head -n 1 "$response")
if [[ $status != 2[0-9][0-9] || ${message%$'\r'} != 'Build successfully submitted.' ]]; then
    printf '::error::Coverity Scan did not accept the build (HTTP %s).\n' "$status"
    printf 'Coverity response: %.200s\n' "${message:-<empty>}"
    exit 1
fi
cat "$response"
