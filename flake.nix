{
  description = "Custom Nix packages shared across Allie's hosts (tcam, homelab)";

  inputs = { };

  outputs = _: {
    # Evaluate against the caller's pkgs and unstable (no extra nixpkgs evaluation).
    lib.mkPackages =
      {
        pkgs,
        unstable ? pkgs,
      }:
      import ./pkgs/t3code { inherit pkgs unstable; };

    # Convenience overlay when pkgs.unstable is already present (e.g. tcam).
    overlays.default =
      final: prev:
      import ./pkgs/t3code {
        pkgs = prev;
        unstable = final.unstable or prev;
      };
  };
}
