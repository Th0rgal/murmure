{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, pkg-config
, makeWrapper
, gnutar
, zstd
, clang
, lld
, binutils
, wayland
, libxkbcommon
, freetype
, harfbuzz
, fontconfig
, vulkan-loader
, mesa
, makeFontsConf
, ibm-plex
, lilex
, dejavu_fonts
, lean-ui-src
}:

let
  leanVersion = "4.36.0";
  leanArchiveSpec = {
    x86_64-linux = {
      artifact = "lean-${leanVersion}-linux.tar.zst";
      sha256 = "2b7ab1ed8b92d2e6abfaf41344823b510064dbc9c0260cac73eb496ab2dea6eb";
    };
    aarch64-linux = {
      artifact = "lean-${leanVersion}-linux_aarch64.tar.zst";
      sha256 = "35471998152191ef809418ce5bf61f8fc5f209e5e3be05b48bdc4949fdb3e726";
    };
  }.${stdenv.hostPlatform.system}
    or (throw "Unsupported system for Lean ${leanVersion}: ${stdenv.hostPlatform.system}");

  leanToolchain = stdenv.mkDerivation {
    pname = "lean4-bin";
    version = leanVersion;
    src = fetchurl {
      url = "https://github.com/leanprover/lean4/releases/download/v${leanVersion}/${leanArchiveSpec.artifact}";
      inherit (leanArchiveSpec) sha256;
    };
    nativeBuildInputs = [ gnutar zstd autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];
    dontConfigure = true;
    dontBuild = true;
    unpackPhase = ''
      runHook preUnpack
      mkdir -p "$out"
      tar --zstd -xf "$src" --strip-components=1 -C "$out"
      runHook postUnpack
    '';
    installPhase = ''
      runHook preInstall
      test -x "$out/bin/lean"
      test -x "$out/bin/lake"
      runHook postInstall
    '';
  };

  fontsConf = makeFontsConf {
    fontDirectories = [ ibm-plex lilex dejavu_fonts ];
  };
in
stdenv.mkDerivation {
  pname = "murmure-settings";
  version = "0.2.0";
  src = ../desktop;

  nativeBuildInputs = [ pkg-config makeWrapper clang lld binutils ];
  buildInputs = [
    wayland
    libxkbcommon
    freetype
    harfbuzz
    fontconfig
    vulkan-loader
  ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" lean/.lake/packages
    cp -R "${lean-ui-src}" lean/.lake/packages/lean-ui
    chmod -R u+w lean/.lake/packages/lean-ui
    export PATH="${clang}/bin:${lld}/bin:${binutils}/bin:${leanToolchain}/bin:$PATH"
    export CC="${clang}/bin/clang"
    export LEAN_CC="${clang}/bin/clang"
    export LEANUI_TEXT_CFLAGS="$(pkg-config --cflags freetype2 harfbuzz)"
    export CPATH="$(pkg-config --cflags-only-I wayland-client xkbcommon freetype2 harfbuzz fontconfig | sed 's/-I//g; s/ /:/g')''${CPATH:+:$CPATH}"
    export LIBRARY_PATH="${leanToolchain}/lib:$(pkg-config --libs-only-L wayland-client xkbcommon freetype2 harfbuzz fontconfig | sed 's/-L//g; s/ /:/g')''${LIBRARY_PATH:+:$LIBRARY_PATH}"
    export LEAN_NUM_THREADS=2
    (cd lean && lake build MurmureSettings MurmureSettingsSpec murmure-settings)
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    export FONTCONFIG_FILE="${fontsConf}"
    export LD_LIBRARY_PATH="${lib.makeLibraryPath [ vulkan-loader mesa ]}"
    lvp="$(find ${mesa}/share/vulkan -name 'lvp_icd*.json' 2>/dev/null | head -n 1 || true)"
    if [ -n "$lvp" ]; then
      export VK_ICD_FILENAMES="$lvp"
      export LIBGL_ALWAYS_SOFTWARE=1
    fi
    lean/.lake/build/bin/murmure-settings --self-test
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/share/applications"
    install -Dm0755 lean/.lake/build/bin/murmure-settings "$out/bin/.murmure-settings-unwrapped"
    makeWrapper "$out/bin/.murmure-settings-unwrapped" "$out/bin/murmure-settings" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ vulkan-loader ]}" \
      --set-default FONTCONFIG_FILE "${fontsConf}"
    cat > "$out/share/applications/murmure-settings.desktop" <<'DESKTOP'
    [Desktop Entry]
    Name=Murmure Preferences
    Comment=Private on-device dictation settings (LeanUI.Kit + voiced)
    Exec=murmure-settings
    Icon=audio-input-microphone
    Terminal=false
    Type=Application
    Categories=Settings;AudioVideo;Utility;
    StartupWMClass=murmure-settings
    DESKTOP
    runHook postInstall
  '';

  meta = {
    description = "Zero-GTK native Wayland + Vulkan 1.3 preferences shell for Murmure & voiced";
    platforms = lib.platforms.linux;
    mainProgram = "murmure-settings";
  };
}
