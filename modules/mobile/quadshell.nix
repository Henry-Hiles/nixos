{
  lib,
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
}
