{
  lib,
  config,
  ...
}:

let
  livekitDomain = "livekit.call.federated.nexus";
  keyName = "continuwuity";
in
{
  networking.firewall.allowedUDPPortRanges = with config.services.livekit.settings.rtc; [
    {
      from = port_range_start;
      to = port_range_end;
    }
  ];

  systemd.services = {
    livekit.serviceConfig.Restart = lib.mkForce "always";
    continuwuity.serviceConfig.LoadCredential = [
      "livekit-secret:${config.age.secrets."livekitSecret.age".path}"
    ];
  };

  quad.matrix.settings.matrix_rtc.livekit = {
    url = "wss://${livekitDomain}";
    api_key = keyName;
    api_secret_file = "/run/credentials/continuwuity.service/livekit-secret";
  };

  services = {
    livekit = {
      enable = true;
      openFirewall = false;
      keyFile = config.age.secrets."livekitKeys.age".path;
      settings = {
        room.auto_create = false;
        # Only the signalling listener, which Caddy proxies; media uses the rtc settings
        bind_addresses = [ "127.0.0.4" ];
        webhook = {
          api_key = keyName;
          urls = [
            "${config.services.matrix-continuwuity.settings.global.well_known.client}/_continuwuity/livekit/webhook"
          ];
        };
      };
    };

    caddy.virtualHosts."${livekitDomain}".extraConfig =
      with config.services.livekit.settings;
      "reverse_proxy ${builtins.head bind_addresses}:${toString port}";
  };
}
