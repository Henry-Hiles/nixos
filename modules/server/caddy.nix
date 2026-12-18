{ config, lib, ... }:
let
  inherit (config.services.caddy) logDir;
in
{
  options.services.caddy.virtualHosts = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { config, ... }:
        {
          config = {
            extraConfig = lib.mkBefore "encode";

            logFormat = ''
              output file ${logDir}/access-${lib.replaceStrings [ "/" " " ] [ "_" "_" ] config.hostName}.log {
                roll_interval 24h
                roll_keep_for 7d
              }
            '';
          };
        }
      )
    );
  };

  config = {
    systemd.services.caddy.serviceConfig.Restart = lib.mkForce "always";

    networking.firewall = {
      allowedUDPPorts = [
        443
      ];
      allowedTCPPorts = [
        80
        443
      ];
    };

    services.caddy = {
      enable = true;
      email = "henry@henryhiles.com";
      globalConfig = ''
        metrics {
          per_host
        }
      '';
    };
  };
}
