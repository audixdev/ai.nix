# ClaudeNix package for the Claude Desktop application.
# This package is built from the upstream Debian package, which is downloaded from Anthropic's APT index.
# The package is unwrapped and installed into an FHS environment, which provides a standard Linux filesystem layout and runtime dependencies for the application.
# General Public License v3.0 or later (GPL-3.0-or-later)
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  buildFHSEnv,
  runCommandLocal,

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
  glib,
  gtk3,
  libdrm,
  libgbm,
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
  pango,
  # Provides libudev without pulling in the whole systemd closure.
  systemdLibs,

  # Loaded at runtime via dlopen, so nothing lists them in DT_NEEDED.
  libayatana-appindicator,
  libglvnd,
  libnotify,
  libpulseaudio,
  libsecret,
  libxcursor,
  pipewire,
  wayland,
  xdg-utils,

  # Cowork's virtual machines.
  libcap_ng,
  libseccomp,
  OVMF,
  virtiofsd,

  # FHS environment.
  mesa,
  systemdMinimal,
  vulkan-loader,

  # Needed for XDG_ICON_DIRS and GSETTINGS_SCHEMAS_PATH.
  adwaita-icon-theme,
  gsettings-desktop-schemas,

  # Command line arguments which are always passed to the application.
  commandLineArgs ? "",
}:

let
  pname = "claude-desktop";

  # Refreshed by packages/claude-desktop/update.py from Anthropic's APT index.
  hashes = lib.importJSON ./hashes.json;
  inherit (hashes) version;
  system = stdenv.hostPlatform.system;
  source = hashes.sources.${system} or (throw "claude-desktop: no upstream .deb for ${system}");

  meta = {
    description = "Desktop application for Claude.ai";
    homepage = "https://claude.ai";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes.sources;
    mainProgram = "claude-desktop";
  };

  # x-scheme-handler/claude registers the OAuth sign-in handler.
  # xdg-desktop-portal rejects the app unless the file is named after its app ID.
  desktopItem = makeDesktopItem {
    name = "com.anthropic.Claude";
    desktopName = "Claude";
    genericName = "AI Assistant";
    comment = "Desktop application for Claude.ai";
    exec = "claude-desktop %U";
    icon = "claude-desktop";
    keywords = [
      "AI"
      "Chat"
      "Assistant"
      "Claude"
      "Code"
      "LLM"
    ];
    categories = [
      "Utility"
      "Development"
    ];
    startupNotify = true;
    startupWMClass = "com.anthropic.Claude";
    singleMainWindow = true;
    mimeTypes = [ "x-scheme-handler/claude" ];
    actions = {
      NewChat = {
        name = "New chat";
        exec = "claude-desktop claude://claude.ai/new";
      };
      NewCode = {
        name = "New Claude Code session";
        exec = "claude-desktop claude://code/new";
      };
    };
  };

  # Cowork probes Debian's fixed firmware paths: /usr/share/OVMF on x86_64,
  # /usr/share/AAVMF on aarch64, where nixpkgs' OVMF already uses the AAVMF_*
  # file names. QEMU itself comes from the host PATH (the NixOS module installs
  # it), which keeps this closure smaller.
  firmwareDir = if stdenv.hostPlatform.isAarch64 then "AAVMF" else "OVMF";
  coworkFirmware = runCommandLocal "claude-desktop-cowork-firmware" { } ''
    mkdir -p $out/share/${firmwareDir}
    ln -s ${OVMF.firmware} ${OVMF.variables} $out/share/${firmwareDir}/
  '';

  unwrapped = stdenv.mkDerivation {
    pname = "${pname}-unwrapped";
    inherit version;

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
      glib
      gsettings-desktop-schemas
      gtk3
      libcap_ng
      libdrm
      libgbm
      libseccomp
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
      pango
      pipewire
      stdenv.cc.cc.lib
      systemdLibs
    ];

    # Forced onto the RUNPATH, since autoPatchelfHook cannot discover them.
    runtimeDependencies = [
      libayatana-appindicator
      libglvnd
      libnotify
      libpulseaudio
      libsecret
      pipewire
      wayland
    ];

    desktopItems = [ desktopItem ];

    # Not dpkg-deb: it tries to restore the setuid bit on chrome-sandbox, which
    # the Nix build sandbox forbids.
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

      # Keep the upstream usr/lib layout so bundled libs (e.g. libffmpeg.so)
      # resolve next to the main binary.
      mkdir -p $out/lib $out/bin $out/share
      cp -a usr/lib/claude-desktop $out/lib/claude-desktop
      cp -a usr/share/icons $out/share/icons
      cp -a usr/share/doc $out/share/doc

      makeWrapper "$out/lib/claude-desktop/claude-desktop" "$out/bin/claude-desktop" \
        --prefix LD_LIBRARY_PATH : "$out/lib/claude-desktop" \
        --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
        --prefix XDG_DATA_DIRS : "$XDG_ICON_DIRS:$GSETTINGS_SCHEMAS_PATH" \
        --add-flags ${lib.escapeShellArg commandLineArgs}

      runHook postInstall
    '';

    inherit meta;
  };
in
# The app downloads and runs generic Linux binaries (Claude Code CLI, uv) at
# runtime, which need an FHS loader path.
buildFHSEnv {
  inherit pname version meta;
  passthru = { inherit unwrapped; };

  targetPkgs = _: [
    unwrapped
    stdenv.cc.cc.lib
    # GPU acceleration
    libglvnd
    mesa
    libgbm
    vulkan-loader
    systemdMinimal # /usr/bin/busctl, used to probe for desktop portals
    virtiofsd
    coworkFirmware
  ];

  runScript = "claude-desktop";

  # buildFHSEnv links only a fixed list of host /etc entries (no gitconfig,
  # xdg, ...). Link every entry the env does not provide itself.
  extraPreBwrapCmds = ''
    host_etc_args() {
      local i
      for i in /etc/*; do
        case " /etc/ld.so.conf /etc/ld.so.cache ''${etc_ignored[*]} ''${symlinks[*]} " in
        *" $i "* | *" $i/"*) ;;
        *) echo --symlink "/.host-etc/''${i#/etc/}" "$i" ;;
        esac
      done
    }
  '';
  extraBwrapArgs = [ "$(host_etc_args)" ];

  extraInstallCommands = ''
    ln -s ${unwrapped}/share $out/share
  '';
}
