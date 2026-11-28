#!/usr/bin/env bash
set -euo pipefail

TAG="v1.1.1"
REPO="https://github.com/argmaxinc/argmax-oss-swift.git"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/build/vendor/argmax-oss-swift"
OUT="$ROOT/build/transcriber"

if [ ! -d "$SRC/.git" ]; then
  mkdir -p "$(dirname "$SRC")"
  git clone --quiet --depth 1 --branch "$TAG" "$REPO" "$SRC"
fi

(cd "$SRC" && BUILD_ALL=1 swift build -c release --product argmax-cli)

rm -rf "$OUT"
mkdir -p "$OUT"
cp "$SRC/.build/release/argmax-cli" "$OUT/quill-transcriber"
find "$SRC/.build/release" -maxdepth 1 -name '*.bundle' -exec cp -R {} "$OUT/" \;
echo "Built $OUT/quill-transcriber"
