{
  imports = [
    ./treefmt.nix
  ];
  perSystem =
    {
      pkgs,
      config,
      ...
    }:
    {
      legacyPackages = pkgs;
      devShells.default = pkgs.mkShell {
        name = "dank-dms-plugins";
        inputsFrom = [
          config.flake-root.devShell
          config.treefmt.build.devShell
        ];
        buildInputs =
          with pkgs;
          (builtins.attrValues config.treefmt.build.programs)
          ++ [
            nil # nix lsp
            qt6.qtdeclarative # qmlls, qmlformat
            (writeShellApplication {
              name = "deploy";
              runtimeInputs = [ jq ];
              text = builtins.readFile ../../scripts/deploy.sh;
            })
            (writeShellApplication {
              name = "sandbox";
              runtimeInputs = [
                bubblewrap
                jq
              ];
              text = builtins.readFile ../../scripts/sandbox.sh;
            })
            (writeShellApplication {
              name = "sandbox-ipc";
              text = builtins.readFile ../../scripts/sandbox-ipc.sh;
            })
          ];
      };
    };
}
