{
  config,
  lib,
  pkgs,
  ...
}:
let
  room = "!NoZ9WFkj3K6clmaCyA:federated.nexus";
  botUser = "@alerts:federated.nexus";
  tokenSecret = "alertsToken.age";

  botEnabled = room != null && config.age.secrets ? ${tokenSecret};
  botPort = 9088;
  alertmanager = config.services.prometheus.alertmanager;

  webhookSecret = "/var/lib/alerts-webhook/secret";
  textfileDir = "/run/dns-probe";

  # Each zone's nameservers, as name = address to query: the primary always, HE once it has the zone
  dns = config.quad.dns;
  dnsServers =
    zone:
    {
      ${dns.primary.name} = dns.primary.address;
    }
    // lib.optionalAttrs zone.secondary (lib.genAttrs dns.secondaries (name: name));

  alert = name: expr: for: severity: description: {
    alert = name;
    inherit expr for;
    labels.severity = severity;
    annotations.description = description;
  };
in
{
  services = {
    prometheus = {
      alertmanagers = [
        {
          static_configs = [
            { targets = [ "${alertmanager.listenAddress}:${toString alertmanager.port}" ]; }
          ];
        }
      ];

      rules = [
        (builtins.toJSON {
          groups = [
            {
              name = "system";
              rules = [
                (alert "TargetDown" "up == 0" "5m" "critical" "Prometheus can't scrape {{ $labels.job }}.")
                (alert "UnitFailed" ''node_systemd_unit_state{state="failed"} == 1'' "5m" "critical"
                  "{{ $labels.name }} has failed."
                )
                (alert "DiskFilling" ''
                  node_filesystem_avail_bytes{fstype=~"ext4|vfat"} / node_filesystem_size_bytes < 0.1
                    unless on (instance, device, mountpoint) node_filesystem_readonly == 1
                '' "15m" "warning" "{{ $labels.mountpoint }} has {{ $value | humanizePercentage }} free.")
                (alert "MemoryLow" "node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes < 0.1" "10m"
                  "warning"
                  "{{ $value | humanizePercentage }} of memory is available."
                )
                (alert "OomKill" "increase(node_vmstat_oom_kill[10m]) > 0" "0m" "warning"
                  "The kernel killed a process for running out of memory."
                )
              ];
            }
            {
              name = "dns";
              rules = [
                (alert "DnsProbeFailing" "dns_probe_success == 0" "15m" "critical"
                  "{{ $labels.server }} isn't answering for {{ $labels.zone }} with a signed SOA."
                )
                (alert "DnsSecondaryBehind" "max by (zone) (dns_soa_serial) - min by (zone) (dns_soa_serial) > 0"
                  "1h"
                  "warning"
                  "Not every nameserver has the latest {{ $labels.zone }}; HE may have stopped transferring it."
                )
                (alert "DnsSignaturesExpiring" "dns_rrsig_expiry_timestamp_seconds - time() < 5 * 86400" "30m"
                  "critical"
                  "{{ $labels.server }} serves {{ $labels.zone }} with signatures that expire in {{ $value | humanizeDuration }}."
                )
                (alert "DnsProbeStale" "time() - dns_probe_last_run_timestamp_seconds > 1800" "0m" "warning"
                  "The DNS probe hasn't run for {{ $value | humanizeDuration }}."
                )
                (alert "CodebergAddressesChanged" "codeberg_pages_addresses_match == 0" "1h" "warning"
                  "codeberg.page's addresses no longer match sly.pictures' A/AAAA records; update the zone."
                )
              ];
            }
          ];
        })
      ];

      alertmanager = {
        enable = true;
        listenAddress = "127.0.0.8";
        extraFlags = [ "--cluster.listen-address=" ];
        configuration = {
          route = {
            receiver = "matrix";
            group_by = [ "alertname" ];
            group_wait = "30s";
            group_interval = "5m";
            repeat_interval = "12h";
          };
          receivers = [
            {
              name = "matrix";
              webhook_configs = [
                {
                  url = "http://127.0.0.1:${toString botPort}/alerts";
                  send_resolved = true;
                  http_config.basic_auth = {
                    username = "alertmanager";
                    password_file = "/run/credentials/alertmanager.service/secret";
                  };
                }
              ];
            }
          ];
        };
      };

      exporters.node = {
        enabledCollectors = [ "textfile" ];
        extraFlags = [ "--collector.textfile.directory=${textfileDir}" ];
      };
    };

    matrix-alertmanager = lib.mkIf botEnabled {
      enable = true;
      port = botPort;
      homeserverUrl = config.services.matrix-continuwuity.settings.global.well_known.client;
      matrixUser = botUser;
      matrixRooms = [
        {
          receivers = [ "matrix" ];
          roomId = room;
        }
      ];
      tokenFile = config.age.secrets.${tokenSecret}.path;
      secretFile = webhookSecret;
    };
  };

  systemd = {
    services = {
      alerts-webhook-secret = {
        description = "Generate the secret Alertmanager uses to call matrix-alertmanager";
        requiredBy = [
          "alertmanager.service"
          "matrix-alertmanager.service"
        ];
        before = [
          "alertmanager.service"
          "matrix-alertmanager.service"
        ];
        path = [ pkgs.openssl ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          StateDirectory = "alerts-webhook";
          StateDirectoryMode = "0700";
        };
        script = ''
          [ -s ${webhookSecret} ] && exit 0
          umask 077
          openssl rand -hex 32 | tr -d '\n' > ${webhookSecret}.tmp
          mv ${webhookSecret}.tmp ${webhookSecret}
        '';
      };

      alertmanager.serviceConfig.LoadCredential = [ "secret:${webhookSecret}" ];

      # Without this, each alert links to Prometheus' own query page, which isn't reachable from outside
      matrix-alertmanager.environment.ALERT_LINKS = "Dashboards:${config.services.grafana.settings.server.root_url}";

      # Checks every nameserver for each zone: its SOA serial and signature expiry. Also
      # whether sly.pictures' flattened records still match codeberg.page.
      dns-probe = {
        description = "Probe the authoritative nameservers for the node exporter";
        path = [
          config.services.knot.package
          pkgs.coreutils
          pkgs.gawk
        ];
        serviceConfig = {
          Type = "oneshot";
          User = config.services.prometheus.exporters.node.user;
          Group = config.services.prometheus.exporters.node.group;
          RuntimeDirectory = "dns-probe";
          RuntimeDirectoryPreserve = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          NoNewPrivileges = true;
        };
        script = ''
          out=${textfileDir}/dns.prom
          q() { kdig +norec +noall +answer +timeout=5 +retry=1 "$@" 2>/dev/null; }
          addrs() { { kdig +short +timeout=5 "$@" A; kdig +short +timeout=5 "$@" AAAA; } 2>/dev/null | sort; }

          # zone, server name, address to query it at
          probe() {
            local labels="zone=\"$1\",server=\"$2\"" answer serial expiry
            # A server that times out is a failed probe, not a reason for set -e to end the run
            answer=$(q +dnssec "@$3" "$1" SOA) || true
            serial=$(awk '$4 == "SOA" { print $7 }' <<< "$answer")
            expiry=$(awk '$4 == "RRSIG" && $5 == "SOA" { print $9 }' <<< "$answer")
            if [ -n "$serial" ] && [ -n "$expiry" ]; then
              echo "dns_probe_success{$labels} 1"
              echo "dns_soa_serial{$labels} $serial"
              echo "dns_rrsig_expiry_timestamp_seconds{$labels} $(date -u -d "''${expiry:0:8} ''${expiry:8:2}:''${expiry:10:2}:''${expiry:12:2}" +%s)"
            else
              echo "dns_probe_success{$labels} 0"
            fi
          }

          {
            echo "# TYPE dns_probe_success gauge"
            echo "# TYPE dns_soa_serial gauge"
            echo "# TYPE dns_rrsig_expiry_timestamp_seconds gauge"
            ${lib.concatLines (
              lib.concatLists (
                lib.mapAttrsToList (
                  domain: zone:
                  lib.mapAttrsToList (
                    name: address:
                    "probe ${
                      lib.escapeShellArgs [
                        domain
                        name
                        address
                      ]
                    }"
                  ) (dnsServers zone)
                ) dns.zones
              )
            )}

            want=$(addrs codeberg.page)
            have=$(addrs @${dns.primary.address} sly.pictures)
            echo "# TYPE codeberg_pages_addresses_match gauge"
            echo "codeberg_pages_addresses_match $([ -n "$want" ] && [ "$want" = "$have" ] && echo 1 || echo 0)"

            echo "# TYPE dns_probe_last_run_timestamp_seconds gauge"
            echo "dns_probe_last_run_timestamp_seconds $(date +%s)"
          } > "$out.tmp"
          mv "$out.tmp" "$out"
        '';
      };
    };

    timers.dns-probe = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2m";
        OnUnitActiveSec = "5m";
      };
    };
  };
}
