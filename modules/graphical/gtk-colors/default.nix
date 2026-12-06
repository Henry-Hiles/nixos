{ config, pkgs, ... }:
let
  css = config.quad.fillNord (builtins.readFile ./gtk.css);
in
{
  # Nord for libadwaita (GTK 4) and adw-gtk3 (GTK 3)
  users.users.quadradical.maid.file.xdg_config = {
    "gtk-3.0/gtk.css".source = pkgs.writeText "gtk3.css" css;
    # libadwaita dims secondary text and borders by opacity, tuned for its near-black background.
    # Nord's is lighter, so dim less. GTK 3 doesn't know CSS variables.
    "gtk-4.0/gtk.css".source = pkgs.writeText "gtk4.css" ''
      ${css}
      :root {
        --dim-opacity: 75%;
        --border-opacity: 20%;
      }
    '';
  };
}
