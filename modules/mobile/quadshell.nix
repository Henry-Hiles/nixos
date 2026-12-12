{
  lib,
  pkgs,
  config,
  inputs,
  ...
}:
{
  imports = [ inputs.quadshell.nixosModules.default ];

  programs.quadshell.enable = true;

  environment.etc."niri/config.kdl".text = ''
    spawn-at-startup "${lib.getExe config.programs.quadshell.package}"
  '';

  environment.systemPackages =
    let
      callisto = pkgs.fetchurl {
        name = "Callisto.ogg";
        url = "https://android.googlesource.com/platform/frameworks/base/+/1cdfff555f4a21f71ccc978290e2e212e2f8b168/data/sounds/ringtones/ogg/Callisto.ogg?format=TEXT";
        hash = "sha256-XNh4R2wxNuqBJC0jr7OxSzD7nSsBMN23Z/EuxHY97mY=";
        downloadToTemp = true;
        postFetch = ''base64 -d "$downloadedFile" > "$out"'';
      };

      sounds = pkgs.runCommand "phone-sound-theme" { } ''
        dir=$out/share/sounds/phone
        install -Dm644 ${callisto} $dir/stereo/phone-incoming-call.ogg
        cat > $dir/index.theme <<EOF
        [Sound Theme]
        Name=Phone
        Inherits=freedesktop
        Directories=stereo

        [stereo]
        OutputProfile=stereo
        EOF
      '';
    in
    [
      sounds
      pkgs.sound-theme-freedesktop
    ];

  programs.dconf = {
    enable = true;
    profiles.user.databases = [ { settings."org/gnome/desktop/sound".theme-name = "phone"; } ];
  };

}
