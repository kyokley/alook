{
  description = "Alook self-hosted application and Docker image";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem =
        { pkgs, config, ... }:
        {
          packages = {
            default = config.packages.alook;
            alook = pkgs.callPackage ./nix/package.nix { };
            docker = pkgs.callPackage ./nix/docker.nix {
              alook = config.packages.alook;
            };
          };
        };
    };
}
