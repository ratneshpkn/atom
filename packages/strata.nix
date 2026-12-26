{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsNoGuiHook,
  bubblewrap,
  gvfs,
  ffmpeg,
  ffmpegthumbnailer,
  imagemagick,
  libraw,
  squashfsTools,
  util-linux,
  coreutils,
  xdg-utils,
  glib,
  gdk-pixbuf,
  gsettings-desktop-schemas,
  librsvg,
  libxkbcommon,
  wayland,
  vulkan-loader,
  fontconfig,
  libpulseaudio,
  alsa-lib,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libxcb,
}:
let
  version = "1.5.1";
  # Loaded at runtime via dlopen: Wayland/X11 clients, Vulkan loader, Fontconfig, audio
  runtimeLibs = [
    wayland
    libxkbcommon
    vulkan-loader
    fontconfig
    libpulseaudio
    alsa-lib
    libx11
    libxcursor
    libxi
    libxrandr
    libxcb
  ];
in
stdenv.mkDerivation {
  pname = "strata";
  inherit version;

  src = fetchurl {
    url = "https://github.com/lgse/strata/releases/download/v${version}/strata-${version}-x86_64-unknown-linux-gnu.tar.gz";
    sha256 = "009v6g323zcv101xms0z11bvsdqv07vcg1l9a57k0v5w3rsabyvq";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsNoGuiHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    glib
    gdk-pixbuf
    gsettings-desktop-schemas
    librsvg
    libxkbcommon
  ];

  # Appended to RUNPATH by autoPatchelfHook (unlike postFixup, which autoPatchelfHook overwrites)
  runtimeDependencies = runtimeLibs;

  # Expose bubblewrap, GVfs GIO module (trash://, network://, monitors), and preview helpers
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix GIO_EXTRA_MODULES : "${gvfs}/lib/gio/modules"
      --prefix PATH : "${lib.makeBinPath [
        bubblewrap
        ffmpeg
        ffmpegthumbnailer
        imagemagick
        libraw
        squashfsTools
        util-linux
        coreutils
        fontconfig
        xdg-utils
      ]}"
      --set STRATA_SANDBOX_ROOT /nix/store
      --set STRATA_SANDBOX_PRLIMIT "${lib.getBin util-linux}/bin/prlimit"
      --set STRATA_SANDBOX_GDK_PIXBUF_MODULE_FILE "${librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache"
      --set STRATA_SANDBOX_PATH "${lib.makeBinPath [
        bubblewrap
        ffmpeg
        ffmpegthumbnailer
        imagemagick
        libraw
        squashfsTools
        util-linux
        coreutils
        fontconfig
      ]}"
    )
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 strata "$out/bin/strata"
    install -Dm644 io.github.lgse.Strata.desktop \
      "$out/share/applications/io.github.lgse.Strata.desktop"
    substituteInPlace "$out/share/applications/io.github.lgse.Strata.desktop" \
      --replace-fail 'Exec=strata' "Exec=$out/bin/strata"
    install -Dm644 io.github.lgse.Strata.svg \
      "$out/share/icons/hicolor/scalable/apps/io.github.lgse.Strata.svg"
    mkdir -p "$out/share/strata"
    cp -r plugins "$out/share/strata/plugins"
    install -Dm644 LICENSE "$out/share/licenses/strata/LICENSE"
    install -Dm644 THIRD_PARTY_LICENSES.md "$out/share/licenses/strata/THIRD_PARTY_LICENSES.md"

    runHook postInstall
  '';

  # Pin Strata (Vulkan/Rune) to the iGPU by exposing only the boot_vga DRM nodes via bubblewrap.
  # Prevents RADV's vkEnumeratePhysicalDevices from waking the suspended dGPU from D3cold
  # (drops launch time from ~2.4s to ~160ms and avoids a ~15W dGPU wake spike).
  postFixup = ''
    mv "$out/bin/strata" "$out/bin/.strata-gapps"
    cat > "$out/bin/strata" << 'EOF'
#!/bin/sh
IGPU_CARD=""
IGPU_RENDER=""
for card in /sys/class/drm/card[0-9]*; do
  case "$card" in *-*) continue ;; esac
  if [ "$(cat "$card/device/boot_vga" 2>/dev/null)" = "1" ]; then
    IGPU_CARD="/dev/dri/$(basename "$card")"
    dev=$(readlink -f "$card/device")
    for r in /sys/class/drm/renderD*; do
      if [ "$(readlink -f "$r/device")" = "$dev" ]; then
        IGPU_RENDER="/dev/dri/$(basename "$r")"
        break
      fi
    done
    break
  fi
done
if [ -n "$IGPU_CARD" ] && [ -n "$IGPU_RENDER" ] && [ -e "$IGPU_CARD" ] && [ -e "$IGPU_RENDER" ]; then
  exec @bwrap@ --dev-bind / / \
    --tmpfs /usr/bin \
    --ro-bind /usr/bin/env /usr/bin/env \
    --ro-bind "@bwrap@" /usr/bin/bwrap \
    --ro-bind "@prlimit@" /usr/bin/prlimit \
    --tmpfs /dev/dri \
    --dev-bind "$IGPU_CARD" "$IGPU_CARD" \
    --dev-bind "$IGPU_RENDER" "$IGPU_RENDER" \
    "@strata_gapps@" "$@"
fi
exec "@strata_gapps@" "$@"
EOF
    substituteInPlace "$out/bin/strata" \
      --replace-fail '@bwrap@' "${bubblewrap}/bin/bwrap" \
      --replace-fail '@prlimit@' "${lib.getBin util-linux}/bin/prlimit" \
      --replace-fail '@strata_gapps@' "$out/bin/.strata-gapps"
    chmod +x "$out/bin/strata"
  '';

  meta = {
    description = "Strata, a keyboard-first file manager for Linux";
    homepage = "https://github.com/lgse/strata";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata";
  };
}
