{
  lib,
  config,
  ...
}:

let
  livekitDomain = "livekit.call.federated.nexus";
  # TODO: remove lk-jwt-service once servers without continuwuity's built-in
  # LiveKit token service (MSC4195) are rare: until then, it lets their users
  # call ours, in calls they start
  lkJwtServiceDomain = "lk-jwt.call.federated.nexus";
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
    lk-jwt-service = {
      serviceConfig.Restart = lib.mkForce "always";
      environment = {
        # The module listens on all addresses; only Caddy needs to reach it
        LIVEKIT_JWT_BIND = lib.mkForce "${builtins.head config.services.livekit.settings.bind_addresses}:${toString config.services.lk-jwt-service.port}";
        LIVEKIT_FULL_ACCESS_HOMESERVERS = config.quad.matrix.domain;
      };
    };
  };

  quad.matrix.settings.matrix_rtc = {
    livekit = {
      url = "wss://${livekitDomain}";
      api_key = keyName;
      api_secret_file = "/run/credentials/continuwuity.service/livekit-secret";
    };
    foci = [
      {
        type = "livekit";
        livekit_service_url = "https://${lkJwtServiceDomain}";
      }
    ];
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
            # For lk-jwt-service's delegated leave events
            "https://${lkJwtServiceDomain}/sfu_webhook"
          ];
        };
      };
    };

    # 0.11.0 and later only run as an application service, which continuwuity
    # doesn't support
    lk-jwt-service = {
      enable = true;
      livekitUrl = "wss://${livekitDomain}";
      keyFile = config.services.livekit.keyFile;
    };

    caddy.virtualHosts = {
      "${livekitDomain}".extraConfig =
        with config.services.livekit.settings;
        "reverse_proxy ${builtins.head bind_addresses}:${toString port}";
      "${lkJwtServiceDomain}".extraConfig =
        "reverse_proxy ${config.systemd.services.lk-jwt-service.environment.LIVEKIT_JWT_BIND}";
    };
  };
}
