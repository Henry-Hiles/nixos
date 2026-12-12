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

  environment.systemPackages = [ pkgs.sound-theme-freedesktop ];

  users.users.quadradical.maid = {
    file.xdg_config."feedbackd/themes/phone.json".text = builtins.toJSON {
      name = "phone";
      parent-name = "default";
      profiles = [
        {
          name = "full";
          feedbacks = [
            {
              event-name = "phone-incoming-call";
              type = "Sound";
              file-name = pkgs.fetchurl {
                name = "Callisto.ogg";
                url = "https://android.googlesource.com/platform/frameworks/base/+/1cdfff555f4a21f71ccc978290e2e212e2f8b168/data/sounds/ringtones/ogg/Callisto.ogg?format=TEXT";
                hash = "sha256-XNh4R2wxNuqBJC0jr7OxSzD7nSsBMN23Z/EuxHY97mY=";
                downloadToTemp = true;
                postFetch = ''base64 -d "$downloadedFile" > "$out"'';
              };
              media-role = "Ringtone";
            }
          ];
        }
      ];
    };
    gsettings.settings.org.sigxcpu.feedbackd.theme = "phone";
  };
}
