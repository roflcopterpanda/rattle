#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Not part of upstream Rattle. This runs the same steps as ../bootstrap.sh (with no compiler
# given), but it can be stopped and rerun: a stage that has finished leaves build/done/N and is
# skipped next time, and stage 1 continues from its WORK folder (see reference/stage0/stage0.sh).
# Use it where one run can't last the whole bootstrap, for example GitHub-hosted runners,
# whose jobs stop after 6 hours. Like bootstrap.sh, it ends with build/rattle.

set -euo pipefail
cd "$(dirname "$0")/.."
source bootstrap/steps.sh

mkdir -p build/done build/stage{1..5}
export ANTT_CACHE_DIR=$PWD/build/stage1/antt-cache

done_() { [ -e "build/done/$1" ]; }
finish() { touch "build/done/$1"; echo "Stage $1 done at $(date -u +%FT%TZ)"; }
start() { echo "Stage $1 starting at $(date -u +%FT%TZ)"; }

# Stage 0 is cheap and its outputs (generated sources, mounts) live outside build/stageN,
# so it always runs. Cargo makes it incremental.
start 0
build_antt
generate_sources
bootstrap/mounts/generate.sh
finish 0

if ! done_ 1; then
  start 1
  compile_with_antt build/stage1/bootstrap
  finish 1
fi

if ! done_ 2; then
  start 2
  # A stage that was cut off is redone from scratch.
  find build/stage2 -mindepth 1 -maxdepth 1 ! -name . -exec rm -rf {} +
  compile_with_prover build/stage1/bootstrap build/stage2
  build_image
  link build/stage1/bootstrap build/stage2 rattle --image $image
  finish 2
else
  # Later stages link with the image, which the cache may not have kept.
  [ -x "$image" ] || build_image
fi

if ! done_ 3; then
  start 3
  rm -rf build/stage3 && mkdir build/stage3
  optimize build/stage2/rattle build/stage3
  link build/stage2/rattle build/stage3 rattle --image $image
  finish 3
fi

for stage in 4 5; do
  if ! done_ $stage; then
    start $stage
    rm -rf build/stage$stage && mkdir build/stage$stage
    optimize build/stage$((stage - 1))/rattle build/stage$stage -O3 --profile compiler/cli/rattle/profile.txt
    link build/stage$((stage - 1))/rattle build/stage$stage rattle --image $image
    finish $stage
  fi
done

diff --recursive --brief build/stage4 build/stage5
install build/stage5/rattle build/rattle
echo "Stages 4 and 5 are equal. The compiler is build/rattle, and no theorem covers it."
sha256sum build/rattle
