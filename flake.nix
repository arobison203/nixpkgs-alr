{
  description = "Custom Nix packages shared across Allie's hosts (tcam, homelab)";

  inputs = {
    # Pinned here, not taken from callers: every host gets the same derivations.
    # Callers must not set `inputs.nixpkgs-alr.inputs.nixpkgs.follows`.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The custom T3 frontend. Bump it with t3codeVersion, in the same commit:
    # `nix flake update t3code-frontend`.
    t3code-frontend = {
      url = "github:arobison203/t3code?ref=garage/bots";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, t3code-frontend, ... }:
    {
      # legacyPackages, not packages: t3codeVersion is a string.
      legacyPackages.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          t3 = import ./pkgs/t3code {
            inherit pkgs;
            unstable = pkgs;
          };
        in
        t3
        // {
          t3code-frontend = import ./pkgs/t3code-frontend {
            inherit pkgs;
            inherit (t3) t3codeVersion t3codePnpm;
            src = t3code-frontend;
          };
          pi-roam = pkgs.callPackage ./pkgs/pi-roam { };
        };
    };
}
