{ pkgs, unstable ? pkgs }:
let
  inherit (pkgs) lib;

  # nixpkgs-unstable lags upstream releases. Bump from
  # https://github.com/pingdotgg/t3code/releases/latest: set version,
  # blank the hashes, and fill them in from the build errors.
  t3codeVersion = "0.1.16";

  src = pkgs.fetchFromGitHub {
    owner = "pingdotgg";
    repo = "t3code";
    tag = "v${t3codeVersion}";
    hash = "sha256-g7iwYrCBnxcIZ/oOC7JmHyY3Z32dVq6R5j0+1MJtw8M=";
  };

  # Its lockfile needs the pnpm in package.json's packageManager; older
  # pnpm fails the frozen install. Bump with T3 when it moves. Upstream's
  # prebuilt binary, not a source build: an overridden Rust pnpm is never
  # in cache.nixos.org, so every host compiled it.
  t3codePnpm = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "pnpm";
    version = "12.26.0";
    src = pkgs.fetchurl {
      url = "https://github.com/pnpm/pnpm/releases/download/v${finalAttrs.version}/pnpm-linux-x64.tar.gz";
      hash = "sha256-GydBLJ2GdjtXIqblY8NPiU6d3PqPYT2HeKR2YztORAI=";
    };
    sourceRoot = ".";
    nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.makeWrapper ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    installPhase = ''
      mkdir -p $out/libexec/pnpm $out/bin
      cp -r pnpm dist $out/libexec/pnpm/
      ln -s $out/libexec/pnpm/pnpm $out/bin/pnpm
      makeWrapper $out/bin/pnpm $out/bin/pnpx --add-flag dlx
    '';
    # fetchPnpmDeps and the pnpm hooks read these.
    passthru = { inherit (unstable.pnpm_12) majorVersion nodejs-slim; };
  });

  pnpmWorkspaces = [
    "@t3tools/monorepo"
    "t3..."
    "@t3tools/desktop..."
    "@t3tools/scripts..."
  ];

  # Shared between t3code (desktop + server) and t3code-server (headless)
  # so there is one pnpmDeps hash to maintain and one FOD to fetch.
  pnpmDeps = unstable.fetchPnpmDeps {
    pnpm = t3codePnpm;
    pname = "t3code-unwrapped";
    version = t3codeVersion;
    inherit src pnpmWorkspaces;
    fetcherVersion = 5;
    hash = "sha256-knQiHSpNtu9qI3Ac52SGrejLsU7AXlQuZpyKH/a18Yg=";
  };

  # Adds `t3 auth session issue --runtime-mode-ceiling`. Without it the CLI
  # can't cap an MCP token above approval-required, so every thread a bot
  # starts stops for approval.
  t3codePatches = [ ./mcp-runtime-mode-ceiling.patch ];

  t3code-resource-monitor = unstable.t3code.resourceMonitor.overrideAttrs {
    version = t3codeVersion;
    inherit src;
    cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
  };

  t3code-unwrapped = (unstable.t3code.unwrapped.override { pnpm_12 = t3codePnpm; }).overrideAttrs (old: {
    version = t3codeVersion;
    inherit src pnpmWorkspaces pnpmDeps;

    # nixpkgs (0.1.8) swaps the dev server's "localhost" for 127.0.0.1;
    # upstream does that itself now, so keep only the license data.
    postPatch = builtins.replaceStrings [
      ''
        substituteInPlace apps/web/vite.config.ts \
          --replace-fail 'const host = explicitHost || "localhost";' \
                         'const host = explicitHost || "127.0.0.1";'
      ''
    ] [ "" ] old.postPatch;

    patches = (old.patches or [ ]) ++ t3codePatches;

    # Prebuilt npm native modules (koffi, transcribe-cpp for voice
    # input, sharp, xa11y) expect FHS library paths; patch their
    # RUNPATHs or voice input fails with "libstdc++.so.6: cannot open".
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.autoPatchelfHook ];
    buildInputs = (old.buildInputs or [ ]) ++ [
      pkgs.stdenv.cc.cc.lib
      pkgs.vulkan-loader
      pkgs.libxkbcommon
    ];
    # Bundled musl variants are never loaded on glibc.
    autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

    # The app names its Wayland window com.t3tools.T3Code (setDesktopName
    # at startup), but the entry claims "t3code". GNOME then matched the
    # window to the icon-less URL-handler entry the app writes to
    # ~/.local/share/applications, so the dock showed a generic icon.
    # GNOME checks StartupWMClass before desktop file names.
    desktopItems = map (item: item.override { startupWMClass = "com.t3tools.T3Code"; }) old.desktopItems;
  });

  t3code = unstable.t3code.override {
    inherit t3code-unwrapped t3code-resource-monitor;
  };

  nodejs = unstable.nodejs_26;

  # Headless server-only build: nodejs_26 + t3code-resource-monitor, no
  # Electron, libsecret, or desktop deps. Reuses pnpmDeps from t3code-unwrapped.
  t3code-server-unwrapped = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "t3code-server-unwrapped";
    version = t3codeVersion;
    inherit src pnpmWorkspaces pnpmDeps;
    patches = t3codePatches;
    strictDeps = true;
    __structuredAttrs = true;

    postPatch = ''
      mkdir -p .generated/third-party-licenses/spdx/v3.28.0
      cp ${pkgs.spdx-license-list-data.json}/json/details/*.json \
        .generated/third-party-licenses/spdx/v3.28.0
    '';

    nativeBuildInputs = [
      pkgs.installShellFiles
      pkgs.makeBinaryWrapper
      pkgs.node-gyp
      nodejs
      pkgs.python3
      unstable.pnpmConfigHook
      t3codePnpm
      pkgs.cacert
    ];

    preBuild = ''
      # pnpm otherwise detects the package version updates below as
      # dependency drift and runs another install, including lifecycle scripts.
      export pnpm_config_verify_deps_before_run=false

      node scripts/update-release-package-versions.ts ${finalAttrs.version}

      export npm_config_nodedir=${nodejs}
      export ELECTRON_SKIP_BINARY_DOWNLOAD=1
      pnpm rebuild --pending "''${pnpmInstallFlags[@]}" --filter '!@t3tools/monorepo' --filter '!@t3tools/desktop'
    '';

    buildPhase = ''
      runHook preBuild
      pnpm vp run --filter t3 build
      pnpm vp cache clean
      runHook postBuild
    '';

    # Many dependencies vendor prebuilt native artifacts for non-host platforms,
    # and some are statically linked. Skip blanket patchelf and patch only the
    # Linux native addons we run in postFixup.
    dontPatchELF = true;
    noAuditTmpdir = true;

    installPhase = ''
      runHook preInstall

      mkdir --parents "$out"/libexec/t3code/apps/server
      cp --recursive --no-preserve=mode node_modules "$out"/libexec/t3code
      cp --recursive --no-preserve=mode apps/server/{node_modules,dist} "$out"/libexec/t3code/apps/server

      find "$out"/libexec/t3code -xtype l -delete

      makeWrapper ${lib.getExe nodejs} "$out"/bin/t3 \
        --add-flags "$out"/libexec/t3code/apps/server/dist/bin.mjs

      runHook postInstall
    '';

    postInstall = lib.optionalString (pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform) ''
      for shell in bash fish zsh; do
        installShellCompletion --cmd t3 --"$shell" <("$out/bin/t3" --completions "$shell")
      done
    '';

    postFixup = lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      for module in "$out"/libexec/t3code/node_modules/.pnpm/node-pty@*/node_modules/node-pty/prebuilds/linux-${pkgs.stdenv.hostPlatform.node.arch}/pty.node; do
        patchelf --add-rpath ${lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ]} "$module"
      done
    '';

    meta = {
      inherit (unstable.t3code.unwrapped.meta)
        description
        homepage
        downloadPage
        license
        platforms
        ;
      changelog = "https://github.com/pingdotgg/t3code/releases/tag/${finalAttrs.src.tag}";
      mainProgram = "t3";
    };
  });

  t3code-server = pkgs.symlinkJoin {
    pname = "t3code-server";
    version = t3codeVersion;
    __structuredAttrs = true;
    strictDeps = true;

    paths = [ t3code-server-unwrapped ];

    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];

    postBuild = ''
      wrapProgram "$out/bin/t3" \
        --set-default T3CODE_TELEMETRY_ENABLED false \
        --set-default T3CODE_RESOURCE_MONITOR_PATH ${lib.getExe t3code-resource-monitor}
    '';

    passthru = {
      unwrapped = t3code-server-unwrapped;
      resourceMonitor = t3code-resource-monitor;
      pnpm = t3codePnpm;
    };

    meta = {
      inherit (t3code-server-unwrapped.meta)
        description
        homepage
        downloadPage
        changelog
        license
        platforms
        mainProgram
        ;
    };
  };
in
{
  inherit
    t3code
    t3code-server
    t3codePnpm
    t3codeVersion
    ;
}
