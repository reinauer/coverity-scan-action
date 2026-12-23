#!/usr/bin/env bash
set -eu

# Exercise the same script as the composite action without a token or upload.
export TOKEN=test EMAIL=test@example.org VERSION=test DESCRIPTION=test PROJECT=test
curl() {
    while [[ $1 != --output ]]; do shift; done
    printf '%s' "$body" > "$2"
    printf '%s' "$status"
    return "$transport"
}
export -f curl

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GITHUB_OUTPUT="$tmp/output" GITHUB_STEP_SUMMARY="$tmp/summary"

check() {
    local result=0 output expected=${4:-}
    : > "$GITHUB_OUTPUT"
    : > "$GITHUB_STEP_SUMMARY"
    export status=$1 body=$2 transport=${5:-0}
    output=$(bash submit.sh) || result=$?
    if [[ $result != "$3" || $(cat "$GITHUB_OUTPUT") != "${expected:+status=$expected}" ]]; then
        cat "$GITHUB_OUTPUT" >&2
        printf '%s\n' "$output" >&2
        echo "HTTP $status: expected exit $3, got $result" >&2
        exit 1
    fi
    if [[ $expected == skipped ]]; then
        [[ $output == *'::notice::Coverity submission skipped'* ]]
        grep -q 'Coverity submission skipped' "$GITHUB_STEP_SUMMARY"
    else
        [[ ! -s $GITHUB_STEP_SUMMARY ]]
    fi
}

accepted='Build successfully submitted.'
busy='Your build is already in the queue for analysis.'
check 200 "$accepted" 0 accepted
check 201 "$accepted"$'\r\n Please ensure that the tool version matches.' 0 accepted
check 200 "$busy" 0 skipped
check 200 "$busy Please wait till analysis finishes before uploading another build." 0 skipped
check 200 'Submission quota exceeded.' 0 skipped
check 200 'The build submission quota for this project has been reached. Next submission permitted on or after 2026-Dec-23  6:50 PM UTC' 0 skipped
check 429 'Too Many Requests' 0 skipped
check 200 '' 1
check 200 '<html>Unexpected response</html>' 1
check 200 'Invalid token' 1
check 302 "$accepted" 1
check 401 "$busy" 1
check 403 'Invalid token' 1
check 500 "$accepted" 1
check 503 "$busy" 1
check 200 "$accepted" 28 '' 28
