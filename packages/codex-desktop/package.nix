# ai.nix package for the ChatGPT / Codex desktop application.
# This package is built from the upstream Debian package, which is downloaded from OpenAI's APT repository.
# The package is unpacked, patched to run against Nix's libraries, and wrapped with the environment the app expects.
# General Public License v3.0 or later (GPL-3.0-or-later)
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,

  # Directly linked (DT_NEEDED). autoPatchelfHook resolves these from
  # buildInputs and fails the build if any are missing.
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libusb1,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  nspr,
  nss,
  openssl,
  pango,
  tpm2-tss,
  # Provides libudev without pulling in the whole systemd closure.
  systemdLibs,

  # Loaded at runtime via dlopen, so nothing lists them in DT_NEEDED.
  libglvnd,
  libnotify,
  libpulseaudio,
  libsecret,
  libxcursor,
  pipewire,
  vulkan-loader,
  wayland,
  xdg-utils,

  # Recommended by the upstream package: Codex works on git repositories.
  git,

  # Needed for XDG_ICON_DIRS and GSETTINGS_SCHEMAS_PATH.
  adwaita-icon-theme,
  gsettings-desktop-schemas,

  # Command line arguments which are always passed to the application.
  commandLineArgs ? "",
}:

let
  pname = "codex-desktop";

  # Refreshed by packages/codex-desktop/update.py from OpenAI's APT index.
  hashes = lib.importJSON ./hashes.json;
  inherit (hashes) version;
  system = stdenv.hostPlatform.system;
  source = hashes.sources.${system} or (throw "codex-desktop: no upstream .deb for ${system}");

  meta = {
    description = "Desktop application for ChatGPT and Codex";
    homepage = "https://developers.openai.com/codex/app";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes.sources;
    mainProgram = "codex-desktop";
  };

  # x-scheme-handler/codex registers the sign-in handler. Upstream also claims
  # http(s) and office file types, which would hijack the default browser, so
  # only the codex scheme is kept.
  desktopItem = makeDesktopItem {
    name = "com.openai.chatgpt";
    desktopName = "ChatGPT";
    genericName = "AI Assistant";
    comment = "ChatGPT and Codex by OpenAI";
    exec = "codex-desktop %U";
    icon = "codex-desktop";
    keywords = [
      "AI"
      "Chat"
      "Assistant"
      "ChatGPT"
      "Codex"
      "Code"
      "LLM"
    ];
    categories = [
      "Utility"
      "Development"
    ];
    startupNotify = true;
    startupWMClass = "ChatGPT";
    singleMainWindow = true;
    mimeTypes = [ "x-scheme-handler/codex" ];
  };
in
stdenv.mkDerivation {
  inherit pname version meta;

  src = fetchurl { inherit (source) url hash; };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [
    adwaita-icon-theme
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gsettings-desktop-schemas
    gtk3
    libdrm
    libgbm
    libusb1
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    openssl
    pango
    pipewire
    stdenv.cc.cc.lib
    systemdLibs
    tpm2-tss
  ];

  # Forced onto the RUNPATH, since autoPatchelfHook cannot discover them.
  runtimeDependencies = [
    libglvnd
    libnotify
    libpulseaudio
    libsecret
    pipewire
    vulkan-loader
    wayland
  ];

  # The Qt 5/6 shims (platform theme integration) are optional and loaded with
  # dlopen when Qt is present, so Qt is not pulled into the closure.
  autoPatchelfIgnoreMissingDeps = [
    "libQt5Core.so.5"
    "libQt5Gui.so.5"
    "libQt5Widgets.so.5"
    "libQt6Core.so.6"
    "libQt6Gui.so.6"
    "libQt6Widgets.so.6"
  ];

  desktopItems = [ desktopItem ];

  # Not dpkg-deb: it tries to restore special permission bits, which the Nix
  # build sandbox forbids.
  unpackPhase = ''
    runHook preUnpack
    ar x $src
    tar xf data.tar.xz
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    # Keep the upstream usr/lib layout: the app finds its resources, bundled
    # node, codex and rg next to the main binary.
    mkdir -p $out/lib $out/bin $out/share/pixmaps
    cp -a usr/lib/chatgpt $out/lib/chatgpt
    cp -a usr/share/doc $out/share/doc
    install -Dm644 usr/share/pixmaps/chatgpt.png $out/share/pixmaps/codex-desktop.png

    makeWrapper "$out/lib/chatgpt/ChatGPT" "$out/bin/codex-desktop" \
      --prefix LD_LIBRARY_PATH : "$out/lib/chatgpt" \
      --suffix PATH : "${
        lib.makeBinPath [
          git
          xdg-utils
        ]
      }" \
      --prefix XDG_DATA_DIRS : "$XDG_ICON_DIRS:$GSETTINGS_SCHEMAS_PATH" \
      --add-flags ${lib.escapeShellArg commandLineArgs}

    runHook postInstall
  '';
}
