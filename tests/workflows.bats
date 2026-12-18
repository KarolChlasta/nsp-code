#!/usr/bin/env bats
# The CI and release workflows and the Dockerfile use pinned versions only, the
# workflows start from read-only permissions, and the release never writes the
# Docker Hub tag prod that the paper cites.

load test_helper

setup() {
    mapfile -t WORKFLOWS < <(git -C "$REPO_ROOT" ls-files -- '.github/workflows/*.yml' | sed "s|^|$REPO_ROOT/|")
}

@test "every action is pinned to a commit SHA, with its version in a comment" {
    local offending
    offending=$(grep -H -E '^\s*(- )?uses:' "${WORKFLOWS[@]}" |
        grep -v -E 'uses: [A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+@[0-9a-f]{40} # v[0-9]+\.[0-9]+\.[0-9]+$' || true)
    if [[ -n $offending ]]; then
        printf 'not pinned: %s\n' "$offending"
        return 1
    fi
}

@test "every tool image in the workflows is pinned to a digest" {
    local offending
    offending=$(grep -H -E '(rhysd|koalaman|hadolint|gitleaks)/[a-z]+:' "${WORKFLOWS[@]}" |
        grep -v -E ':[A-Za-z0-9._-]+@sha256:[0-9a-f]{64}$' || true)
    if [[ -n $offending ]]; then
        printf 'not pinned: %s\n' "$offending"
        return 1
    fi
}

@test "every workflow starts from read-only repository permissions" {
    local file
    for file in "${WORKFLOWS[@]}"; do
        if ! awk '/^permissions:/ { p = 1; next } p && /^  contents: read$/ { ok = 1 } /^[a-z]/ { p = 0 } END { exit !ok }' "$file"; then
            echo "no top-level 'permissions: contents: read' in $file"
            return 1
        fi
    done
}

@test "the release runs only for version tags v2.* and never writes the tag prod" {
    local release=$REPO_ROOT/.github/workflows/release.yml
    grep -q -x '    tags: \["v2\.\*"\]' "$release"
    grep -q 'The tag prod is never written' "$release"
    ! grep -E -q 'type=raw|value=prod' "$release"
}

@test "the base image of the Dockerfile is pinned to a digest" {
    local offending
    offending=$(grep -E '^FROM ' "$REPO_ROOT/nsp-server/Dockerfile" |
        grep -v -E '^FROM [a-z0-9./-]+:[A-Za-z0-9._-]+@sha256:[0-9a-f]{64} AS [a-z]+$|^FROM (base|genesis|awscli)( AS [a-z]+)?$' || true)
    if [[ -n $offending ]]; then
        printf 'not pinned: %s\n' "$offending"
        return 1
    fi
}
