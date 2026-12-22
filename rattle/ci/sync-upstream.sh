#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Not part of upstream Rattle. For .github/workflows/sync.yml, on a full checkout of the branch with our commits.
#
# Moves the fork's main to upstream's newest commit, which it always equals. Then rebases our commits onto that,
# and pushes the result to the branch `upstream-sync` for a build. Our own branch moves only after the build.
# It prints `old=SHA`, our branch as it was, and `commit=SHA`, with no SHA if there is nothing new to build.

set -euo pipefail
upstream=${1:-https://github.com/anthropics/rattle.git}

git fetch --quiet --no-tags "$upstream" main
new=$(git rev-parse FETCH_HEAD)
echo "old=$(git rev-parse HEAD)"

# Without force, so it fails if anything else was committed to main.
if ! git push --quiet origin "$new:refs/heads/main" >&2; then
  echo "::error::could not move main to upstream's $new. If upstream changed .github/workflows, this token may not: use GitHub's Sync fork button, then run this again." >&2
  exit 1
fi

if git merge-base --is-ancestor "$new" HEAD; then
  echo "our branch already has upstream's $new" >&2
  echo "commit="
  exit
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
if ! git rebase --quiet "$new" >&2; then
  git rebase --abort
  echo "::error::our commits conflict with upstream's $new. Rebase them by hand." >&2
  exit 1
fi
# Nothing else uses this branch, and a failed build may have left an older one there.
git push --quiet --force origin HEAD:refs/heads/upstream-sync >&2
echo "commit=$(git rev-parse HEAD)"
