{ inputs, ... }:
{
  imports = [
    inputs.flake-root.flakeModule
    inputs.treefmt-nix.flakeModule
  ];
  perSystem =
    {
      config,
      pkgs,
      ...
    }:
    {
      treefmt.config = {
        inherit (config.flake-root) projectRootFile;
        package = pkgs.treefmt;
        settings.global.excludes = [
          ".direnv/**"
          "flake.lock"
          # NOTE: vendored from github:meatcar/nix-templates#sandbox; keep byte-identical
          ".agents/sandbox/**"
        ];
      };
      formatter = config.treefmt.build.wrapper;
      treefmt.config.programs = {
        ## Nix
        # format nix files
        nixfmt.enable = true;
        # remove unused nix variables (skip with `# deadnix: skip`)
        deadnix.enable = true;
        # highlight antipaterns in nix code
        statix.enable = true;
        ## Shell
        shfmt.enable = true;
        ## Everything else
        oxfmt.enable = true;
      };
      treefmt.config.settings.formatter.qmlformat = {
        command = "${pkgs.qt6.qtdeclarative}/bin/qmlformat";
        options = [ "-i" ];
        includes = [ "*.qml" ];
      };
    };
}
