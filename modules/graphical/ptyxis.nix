{
  config,
  lib,
  pkgs,
  ...
}:
{
  environment.systemPackages = [
    # Ptyxis is single-instance, so plain `ptyxis` just focuses the existing window
    (pkgs.symlinkJoin {
      name = "ptyxis";
      paths = [ pkgs.ptyxis ];
      postBuild = ''
        desktop=$out/share/applications/org.gnome.Ptyxis.desktop
        cp --remove-destination "$(readlink "$desktop")" "$desktop"
        sed -i -e 's/^Exec=ptyxis$/Exec=ptyxis --new-window/' -e '/^DBusActivatable=/d' "$desktop"
      '';
    })
  ];

  programs.nautilus-open-any-terminal = {
    enable = true;
    terminal = "ptyxis";
  };

  users.users.quadradical.maid = {
    # Ptyxis names a palette after its file
    file.xdg_data."org.gnome.Ptyxis/palettes/base16.palette".source =
      let
        inherit (config.quad) colors;
        hex = color: "#${color}";
        variant = {
          Foreground = hex colors.base05;
          Background = hex colors.base00;
          BellForeground = hex colors.base00;
          BellBackground = hex colors.base0A;
          RemoteForeground = hex colors.base00;
          RemoteBackground = hex colors.base0D;
          SuperuserForeground = hex colors.base00;
          SuperuserBackground = hex colors.base08;
        }
        // lib.listToAttrs (lib.imap0 (i: color: lib.nameValuePair "Color${toString i}" (hex color)) config.quad.ansi);
      in
      (pkgs.formats.ini { }).generate "base16.palette" {
        Palette.Name = colors.scheme-name;
        Light = variant;
        Dark = variant;
      };

    gsettings.settings.org.gnome.Ptyxis = rec {
      default-profile-uuid = "quadradical";
      profile-uuids = [ default-profile-uuid ];
      Profiles.${default-profile-uuid}.palette = "base16";
    };
  };
}
