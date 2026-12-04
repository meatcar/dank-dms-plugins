{
  perSystem =
    { pkgs, inputs', ... }:
    let
      dux = inputs'.dux-shell.packages;
    in
    {
      packages.screenshots = pkgs.writeShellApplication {
        name = "screenshots";
        runtimeInputs = with pkgs; [
          dux.dms-shell
          quickshell
          sway
          grim
          dbus
          libnotify
          imagemagick
          jq
          nodejs
          python3
          util-linux
        ];
        runtimeEnv = {
          DMS_QML = "${dux.dms-shell}/share/quickshell/dms";
          DBUS_SESSION_CONF = "${pkgs.dbus}/share/dbus-1/session.conf";
          FONTCONFIG_FILE = pkgs.makeFontsConf {
            fontDirectories = with pkgs; [
              inter
              material-symbols
              fira-code
            ];
          };
          __EGL_VENDOR_LIBRARY_FILENAMES = "${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json";
          LIBGL_DRIVERS_PATH = "${pkgs.mesa}/lib/dri";
          GBM_BACKENDS_PATH = "${pkgs.mesa}/lib/gbm";
          LIBGL_ALWAYS_SOFTWARE = "1";
          GALLIUM_DRIVER = "llvmpipe";
        };
        text = builtins.readFile ../../scripts/screenshots/screenshots.sh;
      };
    };
}
