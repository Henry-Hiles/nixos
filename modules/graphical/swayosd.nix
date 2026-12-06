{ lib, pkgs, ... }:
{
  options.quad.swayosdServer = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    readOnly = true;
    description = "The swayosd server, styled to match the rest of the shell, as a command and its arguments.";
    default = [
      (lib.getExe' pkgs.swayosd "swayosd-server")
      "--style"
      "${pkgs.writeText "swayosd.css" ''
        @import url("file://${pkgs.swayosd}/etc/xdg/swayosd/style.css");

        window#osd {
          background: shade(@theme_bg_color, 1.15);
        }
      ''}"
    ];
  };
}
