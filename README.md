# nixpkgs-alr

Custom Nix packages shared between `tcam` and `homelab`. Built against this flake's own pinned `nixpkgs` (nixos-unstable), so every host gets the same derivations. Don't make it follow a caller's nixpkgs.

## Packages

- `t3code`: T3 Code desktop app + server CLI, patched with `mcp-runtime-mode-ceiling.patch`.
- `t3code-server`: Headless server-only build (`nodejs_26` + `t3code-resource-monitor`, no Electron or desktop dependencies), reusing `t3code`'s `pnpmDeps` hash.
- `t3code-frontend`: The custom T3 frontend (`arobison203/t3code`, `garage/bots`, the Bots section), built for View → Use Custom Frontend….
- `t3codePnpm`, `t3codeVersion`: Shared pnpm binary and version.
- `pi-roam`: Pi Roam (`@earendil-works/pi-roam`), bundled with Node 26.15.1+, `esbuild`, and all `pi-env` remote daemons.

## Usage

```nix
let
  alrPkgs = inputs.nixpkgs-alr.legacyPackages.x86_64-linux;
in
[ alrPkgs.t3code ] # or [ alrPkgs.t3code-server ]
```

Bump nixpkgs with `nix flake update nixpkgs`, then rebuild; callers pick it up with `nix flake update nixpkgs-alr`.

## Bumping T3 Code

The desktop app and the frontend ship together, so bump both in one commit:

1. Merge the new upstream tag into `garage/bots` in `arobison203/t3code`.
2. Set `t3codeVersion` in `pkgs/t3code/default.nix`, blank the hashes, and run `nix flake update t3code-frontend`.
3. Push. CI fails if the frontend is behind `v$t3codeVersion`, and reports any stale hash.
4. Once CI is green, run `nix flake update nixpkgs-alr` in tcam and homelab.

## Binary cache

CI (`.github/workflows/build.yml`) builds both packages on every push to `main` and pushes them to `alr.cachix.org`. Hosts substitute from it with:

```nix
nix.settings = {
  extra-substituters = [ "https://alr.cachix.org" ];
  extra-trusted-public-keys = [ "alr.cachix.org-1:IO+/115xZIYO1w5zmBRWlZuOJejUL72na24Gn/Ba54E=" ];
};
```
