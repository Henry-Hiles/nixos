{
  config,
  pkgs,
  lib,
  ...
}:
{
  programs.fht-compositor = {
    sessionPrograms.swayosd = lib.escapeShellArgs config.quad.swayosdServer;

    settings.keybinds =
      lib.mapAttrs
        (_: args: {
          action = "run-command";
          arg = "${lib.getExe' pkgs.swayosd "swayosd-client"} ${args}";
          repeat = true;
        })
        {
          XF86AudioRaiseVolume = "--output-volume raise";
          XF86AudioLowerVolume = "--output-volume lower";
          XF86AudioMute = "--output-volume mute-toggle";
          XF86AudioMicMute = "--input-volume mute-toggle";
        };
  };
}
