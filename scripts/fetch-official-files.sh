#!/bin/sh
# Fetches the official test files of libwebp, at the commit that the tests
# are written for. They have no licence of their own, so this repository does
# not hold them.
#
#   scripts/fetch-official-files.sh [directory]
#
# The tests use them when WEBP_TEST_DATA names the directory.
set -eu

commit=06ddd96e276c2c638a72d39d3c0f340afd61978c
directory=${1:-test-data/libwebp}

mkdir -p "$directory"
git -C "$directory" init --quiet
git -C "$directory" fetch --quiet --depth 1 \
  https://github.com/webmproject/libwebp-test-data "$commit"
git -C "$directory" checkout --quiet --force FETCH_HEAD

echo "$(find "$directory" -maxdepth 1 -name '*.webp' | wc -l | tr -d ' ') files in $directory"
