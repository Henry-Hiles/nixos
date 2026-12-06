{ config, ... }:
let
  css = config.quad.colors { template = ./gtk.css.mustache; };
in
{
  # base16 colours for libadwaita (GTK 4) and adw-gtk3 (GTK 3)
  users.users.quadradical.maid.file.xdg_config = {
    "gtk-3.0/gtk.css".source = css;
    "gtk-4.0/gtk.css".source = css;
  };
}
