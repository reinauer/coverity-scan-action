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

check() {
    local result=0 output
    export status=$1 body=$2 transport=${4:-0}
    output=$(bash submit.sh) || result=$?
    if [[ $result != "$3" ]]; then
        printf '%s\n' "$output" >&2
        echo "HTTP $status: expected exit $3, got $result" >&2
        exit 1
    fi
}

accepted='Build successfully submitted.'
check 200 "$accepted" 0
check 201 "$accepted"$'\r\n Please ensure that the tool version matches.' 0
check 200 'Your build is already in the queue for analysis.' 1
check 200 '' 1
check 200 '<html>Unexpected response</html>' 1
check 302 "$accepted" 1
check 429 'Submission quota exceeded.' 1
check 500 "$accepted" 1
check 200 "$accepted" 28 28
