{
  config,
  dirUtils,
  inputs,
  lib,
  ...
}:
{
  imports = [ inputs.agenix.nixosModules.default ];
  age = {
    identityPaths = [
      "/home/quadradical/.ssh/id_ed25519"
    ];
    # Only this host's secrets, from secrets/<hostname>/, so no host decrypts another's
    secrets = lib.listToAttrs (
      map (path: {
        name = baseNameOf path;
        value.file = path;
      }) (dirUtils.dirFiles ".age" ../../secrets/${config.networking.hostName})
    );
  };
}
