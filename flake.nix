{
  description = "meatcar's DankMaterialShell plugins";

  inputs = {
    # see docs at https://flake.parts/
    flake-parts.url = "github:hercules-ci/flake-parts";
    nix-templates.url = "github:meatcar/nix-templates/release-26.11";
    nixpkgs.follows = "nix-templates/nixpkgs";
    flake-root.url = "github:srid/flake-root"; # needed by treefmt-nix
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      flake = { };
      imports = [
        inputs.flake-root.flakeModule
        inputs.treefmt-nix.flakeModule
        ./nix/flake-modules/devshell.nix
      ];
      systems = [ "x86_64-linux" ];
    };
}
