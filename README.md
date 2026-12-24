# nixpkgs-alr

Custom Nix packages shared between `tcam` and `homelab`, evaluated against the caller's `pkgs` and `unstable` (no extra nixpkgs input).

## Packages

- `t3code`: T3 Code desktop app + server CLI, patched with `mcp-runtime-mode-ceiling.patch`.
- `t3code-server`: Headless server-only build (`nodejs_26` + `t3code-resource-monitor`, no Electron or desktop dependencies), reusing `t3code`'s `pnpmDeps` hash.
- `t3codePnpm`, `t3codeVersion`: Shared pnpm binary and version for downstream builds (e.g. custom T3 frontends).

## Usage

```nix
let
  alrPkgs = inputs.nixpkgs-alr.lib.mkPackages {
    inherit pkgs;
    unstable = pkgs.unstable; # or inputs.unstable.legacyPackages.${system}
  };
in
[ alrPkgs.t3code ] # or [ alrPkgs.t3code-server ]
```
