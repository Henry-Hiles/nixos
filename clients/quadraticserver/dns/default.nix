{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.quad.dns;
  knot = config.services.knot.package;

  addresses = map (
    address: lib.head (lib.splitString "/" address)
  ) config.systemd.network.networks."30-wan".address;
  ip4 = lib.findFirst (lib.hasInfix ".") null addresses;
  ip6 = lib.findFirst (lib.hasInfix ":") null addresses;

  he = {
    transfer = [
      "216.218.133.2"
      "2001:470:600::2"
    ];
    notify = [
      "216.218.130.2"
      "2001:470:100::2"
    ];
  };

  # SOA serial is a placeholder: with zonefile-load = difference-no-serial,
  # Knot ignores it and keeps its own (unixtime) serial in the journal.
  header = ''
    $TTL 300
    @ SOA ${cfg.primary.name}. henry.henryhiles.com. 1 3600 900 1209600 300

  ''
  + lib.concatMapStrings (name: "@ NS ${name}.\n") ([ cfg.primary.name ] ++ cfg.secondaries);

  zones = lib.mapAttrs (
    domain: _:
    let
      file = pkgs.writeText "${domain}.zone" (
        header
        + builtins.replaceStrings [ "@ip4@" "@ip6@" ] [ ip4 ip6 ] (builtins.readFile ./zones/${domain}.zone)
      );
    in
    pkgs.runCommand "${domain}.zone" { nativeBuildInputs = [ knot ]; } ''
      kzonecheck --origin ${domain} --dnssec off ${file}
      cp ${file} $out
    ''
  ) cfg.zones;
in
{
  options.quad.dns = lib.mkOption {
    type = lib.types.attrs;
    readOnly = true;
    description = "The authoritative setup, for anything that checks on it: the primary, the secondaries, and the zones.";
  };

  config = {
    quad.dns = {
      primary = {
        name = "ns1.federated.nexus";
        address = ip4;
      };
      # Hurricane Electric's public nameservers
      secondaries = [
        "ns2.he.net"
        "ns3.he.net"
        "ns4.he.net"
        "ns5.he.net"
      ];
      # secondary: whether HE has the zone yet
      zones = {
        "federated.nexus".secondary = true;
        "sly.pictures".secondary = true;
        "henryhiles.com".secondary = false;
      };
    };

    networking.firewall = {
      allowedTCPPorts = [ 53 ];
      allowedUDPPorts = [ 53 ];
    };

    services.knot = {
      enable = true;
      settings = {
        # Unbound holds loopback :53, so only bind the public addresses
        server.listen = [
          "${ip4}@53"
          "${ip6}@53"
        ];

        remote.he-notify.address = he.notify;

        acl.he-transfer = {
          address = he.transfer;
          action = "transfer";
        };

        mod-rrl.default = {
          rate-limit = 200;
          slip = 2;
        };

        policy.ed25519 = {
          algorithm = "ed25519";
          ksk-lifetime = 0;
          zsk-lifetime = "90d";
          nsec3 = true;
          nsec3-iterations = 0;
          nsec3-salt-length = 0;
        };

        template.default = {
          global-module = "mod-rrl/default";
          semantic-checks = true;

          dnssec-signing = true;
          dnssec-policy = "ed25519";

          notify = "he-notify";
          acl = "he-transfer";

          zonefile-sync = -1;
          zonefile-load = "difference-no-serial";
          journal-content = "all";
          serial-policy = "unixtime";
        };

        zone = lib.mapAttrs (_: file: { inherit file; }) zones;
      };
    };
  };
}
