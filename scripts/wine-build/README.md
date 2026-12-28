# Wine engine build additions (wine-cx-sikarugir)

Henny's Wine engine is built on the Mac with
[wine-cx-sikarugir](https://github.com/diacunap/wine-cx-sikarugir) from CodeWeavers'
CrossOver source drop. The Wine patches Henny adds live in `../wine-patches/` and are
copied into that tree's `patches/` folder. This folder holds the other changes.

## GStreamer (runtime 11.34.0 and later)

Wine 11 reads video containers through FFmpeg (winedmo), but every Media Foundation
and DirectShow **decoder** (H.264, AAC, WMV, ...) still lives in winegstreamer. The
engine used to be built `--without-gstreamer`, so in-game videos never played. Unity
games show this as a black screen: Bluey: The Videogame stops after the controller
notice because its intro video (`Assets/Video/BlueyTheVideogameIntro.mp4`, stored in
`sharedassets1.resource`) fails with `0xc00d36c4` or `0xc00d5212` in `Player.log`.

Files:

- `build-gstreamer.sh` → `scripts/build-gstreamer.sh`. Unpacks the official universal
  GStreamer macOS packages (runtime and devel, LGPL, gstreamer.freedesktop.org) into
  `build/gstreamer`. It doesn't run an installer or need admin rights.
- `bundle-gstreamer.sh` → `scripts/bundle-gstreamer.sh`. Copies the x86_64 slice of
  23 plugins (demuxers, gst-libav decoders, converters) and the libraries they need into
  the engine: `lib/*.dylib`, `lib/gstreamer-1.0/`, `libexec/gstreamer-1.0/gst-plugin-scanner`.
  GStreamer's own rpaths resolve in that layout. It finds its plugins relative to
  `libgstreamer`, so no environment variables are needed. gst-libav shares Wine's
  FFmpeg 7.1 libraries (same ABI) and adds `libavfilter.10`.
- `wine-cx-sikarugir-gstreamer.patch` (apply with `git apply` in the wine-cx-sikarugir
  checkout): adds the version and checksums to `config.sh`, a GStreamer step to
  `build.sh`, builds `--with-gstreamer`, and calls the bundler from
  `package-engine.sh`. It also bumps `ENGINE_REV` to 5.

The first build after this reconfigures Wine. With ccache that took about five minutes on an M1.
The engine grows by about 20 MB and the runtime archive is 239 MiB.

Plugins from GStreamer's GPL package (x264 and others) are not bundled.
