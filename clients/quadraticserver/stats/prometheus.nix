{ config, ... }:
let
  target = address: {
    targets = [ address ];
    labels.instance = config.networking.hostName;
  };
in
{
  systemd.services.prometheus.serviceConfig.SupplementaryGroups = [
    config.services.matrix-continuwuity.group
  ];

  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.7";
    retentionTime = "90d";

    globalConfig.scrape_interval = "10s";
    scrapeConfigs = [
      {
        job_name = "node";
        static_configs = [
          (with config.services.prometheus.exporters.node; target "${listenAddress}:${toString port}")
        ];
      }
      {
        job_name = "unbound";
        static_configs = [
          (with config.services.prometheus.exporters.unbound; target "${listenAddress}:${toString port}")
        ];
      }
      {
        job_name = "caddy";
        static_configs = [ (target "localhost:2019") ];
      }
      {
        job_name = "continuwuity";
        metrics_path = "/_continuwuity/metrics";
        static_configs = [ (target "localhost") ];
        relabel_configs = [
          {
            target_label = "__unix_socket__";
            replacement = config.services.matrix-continuwuity.settings.global.unix_socket_path;
          }
        ];
      }
    ];

    exporters = {
      node = {
        enable = true;
        listenAddress = "127.0.0.3";
        enabledCollectors = [
          "systemd"
          "processes"
        ];
      };
      unbound = {
        enable = true;
        listenAddress = "127.0.0.5";
        unbound.host = "unix://${config.services.unbound.localControlSocketPath}";
        group = config.services.unbound.group;
      };
    };
  };
}
