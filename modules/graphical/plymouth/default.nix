{ config, pkgs, ... }:
{
  boot = {
    plymouth = {
      enable = true;
      theme = "quad";
      themePackages = [
        (pkgs.runCommand "plymouth-theme-quad" { nativeBuildInputs = [ pkgs.buildPackages.imagemagick ]; } ''
          themeDir=$out/share/plymouth/themes/quad
          mkdir -p $themeDir
          # A transparent border so the logo isn't clipped while it spins
          magick ${../../../logo.png} -background transparent -bordercolor transparent -border 42% $themeDir/logo.png
          cp ${config.quad.colors { template = ./theme.script.mustache; }} $themeDir/quad.script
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
