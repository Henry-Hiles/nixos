{
  pkgs,
  inputs,
  dirUtils,
  lib,
  type,
  ...
}:
{
  environment.systemPackages = lib.optional (type == "desktop") (
    (inputs.wrapper-manager.lib {
      inherit pkgs;
      specialArgs = { inherit inputs; };
      modules = dirUtils.dirFiles ".nix" ./desktop;
    }).config.build.toplevel
  );
}
