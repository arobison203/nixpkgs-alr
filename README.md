# nixpkgs-alr

Custom Nix packages shared between `tcam` and `homelab`. Built against this flake's own pinned `nixpkgs` (nixos-unstable), so every host gets the same derivations. Don't make it follow a caller's nixpkgs.

## Packages

- `t3code`: T3 Code desktop app + server CLI, patched with `mcp-runtime-mode-ceiling.patch`.
- `t3code-server`: Headless server-only build (`nodejs_26` + `t3code-resource-monitor`, no Electron or desktop dependencies), reusing `t3code`'s `pnpmDeps` hash.
- `t3codePnpm`, `t3codeVersion`: Shared pnpm binary and version for downstream builds (e.g. custom T3 frontends).

## Usage

```nix
let
  alrPkgs = inputs.nixpkgs-alr.legacyPackages.x86_64-linux;
in
[ alrPkgs.t3code ] # or [ alrPkgs.t3code-server ]
```

Bump nixpkgs with `nix flake update nixpkgs`, then rebuild; callers pick it up with `nix flake update nixpkgs-alr`.

## Binary cache

CI (`.github/workflows/build.yml`) builds both packages on every push to `main` and pushes them to `alr.cachix.org`. Hosts substitute from it with:

```nix
nix.settings = {
  extra-substituters = [ "https://alr.cachix.org" ];
  extra-trusted-public-keys = [ "alr.cachix.org-1:IO+/115xZIYO1w5zmBRWlZuOJejUL72na24Gn/Ba54E=" ];
};
```
