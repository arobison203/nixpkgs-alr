{
  importNpmLock,
  lib,
  makeWrapper,
  nodejs_26,
  stdenv,
}:
let
  nodejs = nodejs_26;
  pkg = lib.importJSON ./package.json;
  version = pkg.dependencies."@earendil-works/pi-roam";
in
stdenv.mkDerivation {
  pname = "pi-roam";
  inherit version;

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.json
      ./package-lock.json
    ];
  };

  npmDeps = importNpmLock { npmRoot = ./.; };
  npmRebuildFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [
    nodejs
    importNpmLock.npmConfigHook
    makeWrapper
  ];

  # Bundled @earendil-works/pi-env ships remote daemons for 8 OS/arch targets
  # that are pushed over SSH; never patchelf or strip them.
  dontBuild = true;
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/pi-roam" "$out/bin"
    cp -R package.json package-lock.json node_modules "$out/lib/pi-roam/"

    # Pin ESBUILD_BINARY_PATH to the exact matching @esbuild binary in the
    # closure so esbuild never fails version checks or tries to download.
    esbuildBin="$out/lib/pi-roam/node_modules/@esbuild/linux-${stdenv.hostPlatform.node.arch}/bin/esbuild"
    test -x "$esbuildBin"

    makeWrapper ${lib.getExe nodejs} "$out/bin/pi-roam" \
      --add-flags "$out/lib/pi-roam/node_modules/@earendil-works/pi-roam/dist/pi-roam.js" \
      --set-default ESBUILD_BINARY_PATH "$esbuildBin" \
      --suffix PATH : ${lib.makeBinPath [ nodejs ]}

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/pi-roam" --help >/dev/null
    "$out/lib/pi-roam/node_modules/@esbuild/linux-${stdenv.hostPlatform.node.arch}/bin/esbuild" --version
    test -x "$out/lib/pi-roam/node_modules/@earendil-works/pi-env/bin/pi-env-linux-x64/pi-env"
    runHook postInstallCheck
  '';

  passthru = {
    inherit nodejs;
  };

  meta = {
    description = "Pi Roam: self-hosted agent workspace server, CLI, and pi-env daemons";
    homepage = "https://pi.dev";
    license = lib.licenses.mit;
    mainProgram = "pi-roam";
    platforms = [ "x86_64-linux" ];
  };
}
