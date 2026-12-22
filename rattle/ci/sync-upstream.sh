#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Not part of upstream Rattle. Merges upstream's main into the fork's main, for .github/workflows/sync.yml.
# Run it on a full checkout of main. The merge goes to the branch `upstream-sync`, not to main.
# It prints `commit=SHA`, with no SHA if main already has all of upstream.

set -euo pipefail
upstream=${1:-https://github.com/anthropics/rattle.git}

git fetch --quiet --no-tags "$upstream" main
new=$(git rev-parse FETCH_HEAD)
if git merge-base --is-ancestor "$new" HEAD; then
  echo "main already has upstream's $new" >&2
  echo "commit="
  exit
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
if ! git merge --quiet --no-edit -m "Merge upstream $new" "$new" >&2; then
  echo "::error::upstream conflicts with this fork's changes. Merge it into main by hand." >&2
  exit 1
fi
# Nothing else uses this branch, and a failed build may have left an older merge there.
if ! git push --quiet --force origin HEAD:refs/heads/upstream-sync >&2; then
  echo "::error::could not push. If upstream changed .github/workflows, this token may not: use GitHub's Sync fork button." >&2
  exit 1
fi
echo "commit=$(git rev-parse HEAD)"
