#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

NFPM_BIN="${NFPM_BIN:-nfpm}"
if ! command -v "$NFPM_BIN" >/dev/null 2>&1; then
  echo "nfpm was not found. Install it from https://nfpm.goreleaser.com or set NFPM_BIN." >&2
  exit 1
fi

PUB_VERSION="$(awk '/^version:[[:space:]]*/ {print $2; exit}' pubspec.yaml)"
VERSION="${VERSION:-${PUB_VERSION%%+*}}"
BUILD="${BUILD:-${PUB_VERSION#*+}}"
if [ "$BUILD" = "$PUB_VERSION" ] || [ -z "$BUILD" ]; then
  BUILD=1
fi

HOST_ARCH="${ARCH:-$(uname -m)}"
case "$HOST_ARCH" in
  x86_64 | amd64)
    HOST_ARCH=x86_64
    FLUTTER_ARCH=x64
    PKG_ARCH=amd64
    ;;
  aarch64 | arm64)
    HOST_ARCH=aarch64
    FLUTTER_ARCH=arm64
    PKG_ARCH=arm64
    ;;
  *)
    echo "Unsupported architecture: $HOST_ARCH (Flutter Linux supports x86_64 and aarch64)." >&2
    exit 1
    ;;
esac

BUNDLE_DIR="${BUNDLE_DIR:-$ROOT/build/linux/$FLUTTER_ARCH/release/bundle}"
if [ ! -x "$BUNDLE_DIR/terbian" ]; then
  echo "Missing release bundle at $BUNDLE_DIR. Run: flutter build linux --release" >&2
  exit 1
fi

DIST="${DIST:-$ROOT/dist}"
PACKAGING_DIR="$ROOT/packaging"
LICENSE_FILE="$ROOT/LICENSE"
export PKG_ARCH="$PKG_ARCH"
export PKG_VERSION="$VERSION"
export PKG_BUILD="$BUILD"
export BUNDLE_DIR
export PACKAGING_DIR
export LICENSE_FILE

mkdir -p "$DIST"
rm -rf "$DIST/terbian"
rm -f "$DIST"/*.deb "$DIST"/*.rpm "$DIST"/*.tar.xz

cleanup() {
  rm -rf "$DIST/terbian"
  rm -f "$DIST/nfpm.yaml"
}
trap cleanup EXIT

cp -a "$BUNDLE_DIR/." "$DIST/terbian/"
cp "$LICENSE_FILE" "$DIST/terbian/LICENSE"

CONFIG="$DIST/nfpm.yaml"
envsubst '${PKG_ARCH} ${PKG_VERSION} ${PKG_BUILD} ${BUNDLE_DIR} ${PACKAGING_DIR} ${LICENSE_FILE}' \
  < "$PACKAGING_DIR/nfpm.yaml" > "$CONFIG"

"$NFPM_BIN" package --config "$CONFIG" --packager deb --target "$DIST"
"$NFPM_BIN" package --config "$CONFIG" --packager rpm --target "$DIST"
rm -f "$CONFIG"

TARBALL="$DIST/terbian-$VERSION-linux-$HOST_ARCH.tar.xz"
tar --owner=0 --group=0 --numeric-owner -C "$DIST" -cJf "$TARBALL" terbian

echo
echo "Built packages:"
ls -lh "$DIST"/*.deb "$DIST"/*.rpm "$TARBALL"
