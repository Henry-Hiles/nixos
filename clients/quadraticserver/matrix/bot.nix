{
  inputs,
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [ inputs.nexusbot.nixosModules.default ];

  systemd.services.nexusbot = rec {
    # The bot exits if it can't reach the homeserver at startup, and it does that through Caddy
    # Without this, switching restarts it alongside them, so it fails and the switch reports a failed unit
    wants = [
      "continuwuity.service"
      "caddy.service"
    ];
    after = wants;

    # TODO: remove on a nixpkgs with the fixed dart-fixup-hook.sh (already on master): since c555305
    # its wrapper puts literal quotes around LD_LIBRARY_PATH entries, so libsqlite3.so isn't found
    environment.LD_LIBRARY_PATH = lib.makeLibraryPath [
      pkgs.sqlite
      pkgs.openssl
    ];
  };

  services =
    let
      socket = "/var/run/nexusbot/socket";
      domain = "register.federated.nexus";
    in
    {
      nexusbot = {
        enable = true;
        # An access token from a password login, made before continuwuity switched to Kanidm logins
        botTokenFile = config.age.secrets."botToken.age".path;
        args = [
          "--socket"
          socket
          "--homeserver"
          config.services.matrix-continuwuity.settings.global.well_known.client
          "--adminRoom"
          "#admins:federated.nexus"
          "--successUri"
          "https://federated.nexus/success"
          "--failureUri"
          "https://federated.nexus/failure"
          "--registerUri"
          "https://federated.nexus/register/"
        ];
        group = "caddy";
      };

      caddy.virtualHosts."${domain}".extraConfig = "reverse_proxy unix/${socket}";
    };
}
