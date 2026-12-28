#!/bin/bash
# Henny: copies the GStreamer pieces winegstreamer needs into an engine bundle.
# Usage: scripts/bundle-gstreamer.sh <wswine.bundle>
#
# Layout mirrors GStreamer.framework/Versions/1.0, rooted at the bundle itself, so the
# framework's own install names and rpaths resolve unchanged and GStreamer's relocation
# (plugins in <libdir of libgstreamer>/gstreamer-1.0) finds its plugins:
#   wswine.bundle/lib/libgst*.dylib, libglib*, ...     (next to Wine's own dylibs)
#   wswine.bundle/lib/gstreamer-1.0/libgst<plugin>.dylib
#   wswine.bundle/libexec/gstreamer-1.0/gst-plugin-scanner
# GStreamer 1.26 uses @rpath/libX.dylib with rpaths @loader_path/.. (plugins) and
# @loader_path/../lib (libraries, scanner); winegstreamer.so already has @loader_path/../..
# Everything is thinned to x86_64: Wine runs under Rosetta.
set -euo pipefail
source "$(dirname "$0")/../config.sh"

B="$1"
UNIX="$B/lib/wine/x86_64-unix"
[ -f "$UNIX/winegstreamer.so" ] || { echo "winegstreamer.so not built (GStreamer missing at configure time?)" >&2; exit 1; }

# Plugins Media Foundation, DirectShow and WMReader use through winegstreamer: demuxers
# (decodebin/typefind, MP4, Matroska/WebM, Ogg, AVI, WAV, ASF), decoders (libav covers H.264,
# HEVC, VP8/9, AAC, MP3, WMV/WMA...), converters and app sources/sinks.
PLUGINS="coreelements app typefindfunctions playback isomp4 matroska ogg avi wavparse asf
id3demux audioparsers videoparsersbad libav vorbis opus vpx audioconvert audioresample
videoconvertscale videofilter deinterlace volume"

mkdir -p "$B/lib/gstreamer-1.0" "$B/libexec/gstreamer-1.0"
queue=()
for p in $PLUGINS; do
    f="$GST/lib/gstreamer-1.0/libgst$p.dylib"
    [ -f "$f" ] || { echo "missing GStreamer plugin $p" >&2; exit 1; }
    lipo "$f" -thin x86_64 -output "$B/lib/gstreamer-1.0/libgst$p.dylib" 2>/dev/null || cp "$f" "$B/lib/gstreamer-1.0/"
    queue+=("$B/lib/gstreamer-1.0/libgst$p.dylib")
done
lipo "$GST/libexec/gstreamer-1.0/gst-plugin-scanner" -thin x86_64 \
    -output "$B/libexec/gstreamer-1.0/gst-plugin-scanner"
queue+=("$B/libexec/gstreamer-1.0/gst-plugin-scanner" "$UNIX/winegstreamer.so")

# Copy every @rpath dylib the plugins, the scanner and winegstreamer.so pull in. Names Wine
# already ships (FFmpeg 7.1: libavcodec.61, libavformat.61, libavutil.59...) are shared, not
# duplicated: both are FFmpeg 7.1 builds with the same ABI.
while [ ${#queue[@]} -gt 0 ]; do
    f="${queue[0]}"; queue=("${queue[@]:1}")
    self="$(otool -D "$f" 2>/dev/null | awk 'NR==2 {print $1}')"
    for dep in $(otool -L "$f" | awk 'NR>1 && $1 ~ /^@rpath\// {print $1}'); do
        [ "$dep" = "$self" ] && continue
        name="${dep#@rpath/}"; name="${name#lib/}"
        [ -e "$B/lib/$name" ] || [ -e "$UNIX/$name" ] && continue
        src="$GST/lib/$name"
        [ -e "$src" ] || { echo "$f needs $dep, not in GStreamer" >&2; exit 1; }
        lipo "$src" -thin x86_64 -output "$B/lib/$name" 2>/dev/null || cp -L "$src" "$B/lib/$name"
        queue+=("$B/lib/$name")
    done
done

# package-engine.sh ad-hoc signs every dylib/.so afterwards; the scanner is signed here.
codesign -f -s - "$B/libexec/gstreamer-1.0/gst-plugin-scanner"

cp "$GST/share/licenses/gstreamer-1.0/"* "$B/share/wine/" 2>/dev/null || true
echo "GStreamer $GST_VERSION bundled: $(ls "$B/lib/gstreamer-1.0" | wc -l | tr -d ' ') plugins, $(du -sh "$B/lib/gstreamer-1.0" | cut -f1) plugins dir"
