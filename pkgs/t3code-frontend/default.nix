# The custom T3 frontend (arobison203/t3code, the Bots section), loaded by
# the desktop app through View → Use Custom Frontend…. It must sit on the
# same upstream release as t3codeVersion; CI fails the build otherwise.
{
  pkgs,
  src,
  t3codeVersion,
  t3codePnpm,
}:
pkgs.stdenv.mkDerivation (finalAttrs: {
  pname = "t3code-frontend";
  version = "${t3codeVersion}-${builtins.substring 0 7 src.rev}";
  inherit src;
  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [
    pkgs.nodejs_26
    pkgs.pnpmConfigHook
    t3codePnpm
  ];

  # The root carries vite-plus (`vp`). The license notices also list the
  # server and desktop deps, so install those too or third-party-licenses.json
  # comes out shorter than the bundled one.
  pnpmWorkspaces = [
    "@t3tools/monorepo"
    "@t3tools/web..."
    "t3..."
    "@t3tools/desktop..."
  ];
  # A `github:owner/repo#sha&path:dir` dep locks to a codeload tarball
  # with an integrity hash, so this fetch covers it without git. Keep
  # such packages build-free: the fetch runs with --ignore-scripts.
  # If the lockfile changed, blank the hash and take it from the build error.
  pnpmDeps = pkgs.fetchPnpmDeps {
    pnpm = t3codePnpm;
    inherit (finalAttrs) pname version src pnpmWorkspaces;
    fetcherVersion = 5;
    hash = "sha256-+d1DXudweK98hZbciSMLUeIDzPJkcgfDRg5ZEB8+KrY=";
  };

  # The license notices plugin reads SPDX texts from here instead of
  # fetching them (same as nixpkgs' t3code).
  postPatch = ''
    mkdir -p .generated/third-party-licenses/spdx/v3.28.0
    cp ${pkgs.spdx-license-list-data.json}/json/details/*.json \
      .generated/third-party-licenses/spdx/v3.28.0
  '';

  buildPhase = ''
    runHook preBuild
    # Otherwise the version comes from git tags, which the source lacks.
    export APP_VERSION=${t3codeVersion}
    pnpm --filter @t3tools/web run build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -r apps/web/dist $out
    runHook postInstall
  '';
})
