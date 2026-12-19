#!/bin/sh
# Xcode Cloud runs this after cloning, before resolving packages and building (ADR 0054).
# 1. Runs the checks `fastlane test_all` runs first: icon metadata and the test-plan check.
# 2. Prunes CI.xctestplan to the tests this change affects (scripts/test_selection.py).
# The clone has no Firebase config (it isn't in git, ADR 0070), so cloud test runs never configure Firebase.
set -eu

# It rewrites a tracked file in the checkout (the CI test plan): never on a Mac.
if [ "${CI:-}" != "TRUE" ]; then
    echo "ci_post_clone.sh runs in Xcode Cloud only (CI=TRUE); nothing done" >&2
    exit 1
fi

IOS_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO_ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$IOS_ROOT")}"

step() {
    echo "== ci_post_clone: $1"
}
fail() {
    echo "error: ci_post_clone: $1 failed" >&2
    exit 1
}

step "icon metadata"
python3 -I "$REPO_ROOT/scripts/validate_icon_metadata.py" || fail "icon metadata check"

step "merge private icons"
# No ~/.config/keep/icons/ in the cloud: warns and leaves the tracked card icons only (KEEP-160).
python3 -I "$REPO_ROOT/scripts/merge_icons.py" || fail "icon merge"

step "raw colors"
python3 -I "$IOS_ROOT/scripts/check_raw_colors.py" || fail "raw color check"

step "test plans"
python3 -I "$IOS_ROOT/scripts/test_selection.py" check || fail "test-plan check"

step "affected tests"
# PR builds diff against the target branch's commit; manual builds against origin/main. A base that
# can't be fetched makes test_selection.py select everything, so a missing base never skips tests.
cd "$REPO_ROOT"
if [ -n "${CI_PULL_REQUEST_TARGET_COMMIT:-}" ]; then
    BASE="$CI_PULL_REQUEST_TARGET_COMMIT"
    BASE_BRANCH="${CI_PULL_REQUEST_TARGET_BRANCH:-main}"
else
    BASE="origin/main"
    BASE_BRANCH="main"
fi
if ! git cat-file -e "$BASE^{commit}" 2>/dev/null; then
    git fetch --no-tags origin "$BASE_BRANCH:refs/remotes/origin/$BASE_BRANCH" || echo "warning: couldn't fetch $BASE_BRANCH"
fi
if [ "$(git rev-parse --is-shallow-repository 2>/dev/null)" = "true" ]; then
    git fetch --no-tags --unshallow origin || echo "warning: couldn't unshallow the clone"
fi
python3 -I "$IOS_ROOT/scripts/test_selection.py" affected --base "$BASE" --head HEAD --write-plan \
    || fail "test selection"
