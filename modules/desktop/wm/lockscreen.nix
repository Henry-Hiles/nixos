{
  config,
  pkgs,
  lib,
  ...
}:
{
  services.logind.settings.Login.HandlePowerKey = "suspend";

  quad.sessionPrograms.hypridle = "${lib.getExe pkgs.hypridle} --config ${pkgs.writeText "hypridle.conf" ''
    general {
      lock_cmd = ${config.quad.lock}
      before_sleep_cmd = loginctl lock-session
    }
  ''}";

  programs.mango.settings = {
    # We log in automatically, so lock straight away.
    global.exec_once = [ "${config.quad.lock}" ];
    bind.default.norepeat."SUPER+l" = "spawn,${config.quad.lock}";
  };
}
