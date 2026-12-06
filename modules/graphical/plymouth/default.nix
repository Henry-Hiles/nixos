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
        patches = old.patches or [ ] ++ [
          # Quitting with --retain-splash crashes, as the frame timer outlives the splash
          # TODO: drop once https://gitlab.freedesktop.org/plymouth/plymouth/-/merge_requests/526 is in a release
          (pkgs.fetchpatch {
            name = "ply-boot-splash-stop-frame-updates-when-freeing.patch";
            url = "https://gitlab.freedesktop.org/plymouth/plymouth/-/commit/ccd0f454a28417282e5f87f7a1186c0b393d2b12.patch";
            includes = [ "src/libply-splash-core/ply-boot-splash.c" ];
            hash = "sha256-ta6dYUbokC1PLIuu31EJnf0drrMTgaSdDJNRh9u8Z5Y=";
          })
        ];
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
