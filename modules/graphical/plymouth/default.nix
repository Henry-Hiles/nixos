{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Plymouth wants "r, g, b" as 0-1 floats
  float =
    hex:
    lib.concatMapStringsSep ", " (
      i: toString (lib.fromHexString (builtins.substring i 2 hex) / 255.0)
    ) [ 0 2 4 ];

  script = pkgs.writeText "theme.script" (
    builtins.replaceStrings
      [ "@background@" "@foreground@" ]
      [ (float config.quad.nord.nord0) (float config.quad.nord.nord5) ]
      (builtins.readFile ./theme.script)
  );
in
{
  # Leave the last splash frame on screen until the compositor takes over, rather than going black
  # between Plymouth quitting and the session drawing.
  systemd.services.plymouth-quit.serviceConfig.ExecStart = [
    ""
    # "-": like upstream, Plymouth not running (e.g. on a switch) isn't an error
    "-${lib.getExe' config.boot.plymouth.package "plymouth"} quit --retain-splash"
  ];

  boot = {
    plymouth = {
      enable = true;
      package = pkgs.plymouth.overrideAttrs (old: {
        patches = old.patches or [ ] ++ [ ./retain-splash-free-frame-timeout.patch ];
      });
      theme = "quad";
      themePackages = [
        (pkgs.runCommand "plymouth-theme-quad" { nativeBuildInputs = [ pkgs.buildPackages.imagemagick ]; } ''
          themeDir=$out/share/plymouth/themes/quad
          mkdir -p $themeDir
          # A transparent border so the logo isn't clipped while it spins
          magick ${../../../logo.png} -resize 384x384 -background transparent -bordercolor transparent -border 42% $themeDir/logo.png
          cp ${script} $themeDir/quad.script
          cat > $themeDir/quad.plymouth <<EOF
          [Plymouth Theme]
          Name=Quad
          ModuleName=script

          [script]
          ImageDir=$themeDir
          ScriptFile=$themeDir/quad.script
          EOF
        '')
      ];
    };

    consoleLogLevel = 3;
    kernelParams = [
      "quiet"
      "udev.log_level=3"
      "rd.udev.log_level=3"
    ];
  };
}
