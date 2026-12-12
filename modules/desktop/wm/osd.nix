{
  config,
  pkgs,
  lib,
  ...
}:
{
  quad.sessionPrograms.swayosd = lib.escapeShellArgs config.quad.swayosdServer;

  programs.mango.settings.bind.default =
    lib.mapAttrs (_: args: "spawn,${lib.getExe' pkgs.swayosd "swayosd-client"} ${args}")
      {
        XF86AudioRaiseVolume = "--output-volume raise";
        XF86AudioLowerVolume = "--output-volume lower";
        XF86AudioMute = "--output-volume mute-toggle";
        XF86AudioMicMute = "--input-volume mute-toggle";
      };
}
