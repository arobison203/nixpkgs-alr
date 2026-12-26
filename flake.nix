{
  description = "Custom Nix packages shared across Allie's hosts (tcam, homelab)";

  # Pinned here, not taken from callers: every host gets the same derivations.
  # Callers must not set `inputs.nixpkgs-alr.inputs.nixpkgs.follows`.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    {
      # legacyPackages, not packages: t3codeVersion is a string.
      legacyPackages.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in
        import ./pkgs/t3code {
          inherit pkgs;
          unstable = pkgs;
        };
    };
}
