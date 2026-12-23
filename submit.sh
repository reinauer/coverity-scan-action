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
message=${message%$'\r'}
if [[ $status == 2[0-9][0-9] && $message == 'Build successfully submitted.' ]]; then
    if [[ -n ${GITHUB_OUTPUT:-} ]]; then
        echo 'status=accepted' >> "$GITHUB_OUTPUT"
    fi
    cat "$response"
    exit 0
fi

# Only a temporary refusal is safe to skip. An HTTP 200 alone says
# nothing about acceptance, and authentication failures need attention.
reason=
if [[ $status == 429 ]]; then
    reason='Coverity rate limit reached'
elif [[ $status == 2[0-9][0-9] ]]; then
    case "$message" in
        'Your build is already in the queue for analysis.'*)
            reason='An earlier build is still queued for analysis' ;;
        'Submission quota exceeded.'*|'The build submission quota for this project has been reached.'*)
            reason='Coverity submission quota reached' ;;
    esac
fi
if [[ -n $reason ]]; then
    printf '::notice::Coverity submission skipped. %s.\n' "$reason"
    printf 'Coverity response: %.200s\n' "${message:-<empty>}"
    if [[ -n ${GITHUB_OUTPUT:-} ]]; then
        echo 'status=skipped' >> "$GITHUB_OUTPUT"
    fi
    if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
        printf '### Coverity submission skipped\n\n%s. No new analysis was submitted for this run.\n\nCoverity response: %.200s\n' \
            "$reason" "${message:-<empty>}" >> "$GITHUB_STEP_SUMMARY"
    fi
    exit 0
fi

printf '::error::Coverity Scan did not accept the build (HTTP %s).\n' "$status"
printf 'Coverity response: %.200s\n' "${message:-<empty>}"
exit 1
