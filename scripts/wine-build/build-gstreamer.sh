#!/bin/bash
# Henny: GStreamer for winegstreamer (Media Foundation / DirectShow decoders: H.264, AAC, ...).
# Wine 11 only demuxes through FFmpeg (winedmo); every decoder MFT still lives in
# winegstreamer, so without GStreamer videos in games (Unity VideoPlayer etc.) never play.
#
# Unpacks the official universal GStreamer macOS packages (LGPL, gstreamer.freedesktop.org)
# into $GST (no installer, no admin rights) so build-wine.sh can compile against them and
# package-engine.sh can bundle the x86_64 slice of the libraries and plugins it needs.
set -euo pipefail
source "$(dirname "$0")/../config.sh"

[ -f "$GST/lib/libgstreamer-1.0.0.dylib" ] && [ -f "$GST/include/gstreamer-1.0/gst/gst.h" ] && {
    echo "GStreamer $GST_VERSION already unpacked"; exit 0; }

base="https://gstreamer.freedesktop.org/data/pkg/osx/$GST_VERSION"
fetch "$base/gstreamer-1.0-$GST_VERSION-universal.pkg" "$GST_SHA256" "gstreamer-1.0-$GST_VERSION-universal.pkg"
fetch "$base/gstreamer-1.0-devel-$GST_VERSION-universal.pkg" "$GST_DEVEL_SHA256" "gstreamer-1.0-devel-$GST_VERSION-universal.pkg"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
rm -rf "$GST"; mkdir -p "$GST"
for pkg in "gstreamer-1.0-$GST_VERSION-universal.pkg" "gstreamer-1.0-devel-$GST_VERSION-universal.pkg"; do
    name="${pkg%.pkg}"
    pkgutil --expand-full "$DL/$pkg" "$work/$name"
    # A distribution pkg holds one component pkg per GStreamer module; each Payload is a
    # slice of GStreamer.framework/Versions/1.0.
    find "$work/$name" -type d -name Payload -prune | while read -r payload; do
        src="$payload"
        [ -d "$payload/Versions/1.0" ] && src="$payload/Versions/1.0"
        ditto "$src" "$GST"
    done
done
[ -f "$GST/lib/libgstreamer-1.0.0.dylib" ] || { echo "no libgstreamer in the packages" >&2; exit 1; }
[ -f "$GST/include/gstreamer-1.0/gst/gst.h" ] || { echo "no GStreamer headers in the devel package" >&2; exit 1; }
echo "GStreamer $GST_VERSION unpacked at $GST"
