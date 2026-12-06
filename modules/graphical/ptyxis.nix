{ pkgs, ... }:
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

  users.users.quadradical.maid.gsettings.settings =
    let
      profile = "quadradical";
    in
    {
      org.gnome.Ptyxis = {
        default-profile-uuid = profile;
        profile-uuids = [ profile ];
      };
      "org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/${profile}/".palette = "nord";
    };
}
