#!/usr/bin/env bash
# Fails when a release tag does not match SDKInfo.version in Internal/Event.swift.
# Usage: scripts/check-version-tag.sh <tag>   (accepts "0.5.0" and "v0.5.0")
set -euo pipefail

tag="${1:?usage: check-version-tag.sh <tag>}"
tag="${tag#refs/tags/}"
tag_version="${tag#v}"

root="$(cd "$(dirname "$0")/.." && pwd)"
file="$root/Sources/AnalyticsDrop/Internal/Event.swift"

# static let version = "analyticsdrop-ios/0.5.0"
sdk_version="$(grep -E 'static let version = "analyticsdrop-ios/' "$file" \
  | sed -E 's/.*"analyticsdrop-ios\/([^"]+)".*/\1/')"

if [ -z "$sdk_version" ]; then
  echo "error: could not read SDKInfo.version from $file" >&2
  exit 1
fi

if [ "$sdk_version" != "$tag_version" ]; then
  echo "error: tag $tag does not match SDKInfo.version $sdk_version ($file)." >&2
  echo "Bump SDKInfo.version before you tag the release." >&2
  exit 1
fi

echo "ok: tag $tag matches SDKInfo.version $sdk_version"
