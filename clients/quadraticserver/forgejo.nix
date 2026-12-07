{
  pkgs,
  config,
  lib,
  ...
}:
let
  client = "forgejo";
  sourceName = "Federated Nexus";
  cfg = config.services.forgejo;
in
{
  networking.firewall.allowedTCPPorts = [ 22 ];
  services =
    let
      domain = "git.federated.nexus";
      socket = "/run/forgejo/socket";
      iocaineSocket = "/run/iocaine/socket";

      disallowed = {
        enforced = [
          "/explore/*?*"
          "/repo/create"
          "/repo/migrate"
          "/org/create"
          "/*/*/fork"
          "/*/*/watchers"
          "/*/*/stargazers"
          "/*/*/forks"
          "/*/*/src/"
          "/*/*/blame/"
          "/*/*/commit/"
          "/*/*/commits/"
          "/*/*/tags"
          "/*/*/graph"
          "/*/*/branches"
          "/*/*/compare"
          "/*/*/lastcommit/"
          "/*/*/activity"
          "/*/*/activity_author_data"
          "/*/*/actions"
          "/*/*/projects"
          "/*/*/labels"
          "/*/*/milestones"
          "/*/*/find/"
          "/*/*/tree-list/"
          "/*/*/search/"
          "/*/-/code"
          "/*/*/issues/new"
          "/*/*/issues?*"
          "/*/*/pulls?*"
          "/*/*/pulls/*/files"
          "/*/*/pulls/*/commits"
          "/*/*/archive/"
          "/*lang=*"
          "/*redirect_to=*"
          "/*tab=*"
          "/*q=*"
          "/*sort=*"
          "/*repo-search-archived=*"
        ];
        exempt = [
          "/api/"
          "/avatars/"
          "/user/"
          "/swagger.*.json"
          "/*/*/raw/"
          "/*/*/media/"
          "/*/*/rss/branch/"
          "/*/*/atom/branch/"
          "/attachments/"
          "/*/*/attachments/"
          "/*/*/issues/*/attachments/"
          "/*/*/pulls/*/attachments/"
          "/*/*/releases/attachments"
          "/*/*/releases/download"
          "/*.bundle$"
          "/*.patch$"
          "/*.diff$"
          "/*.atom$"
          "/*.rss$"
        ];
      };

      robotsTxt = pkgs.writeTextDir "robots.txt" ''
        User-agent: *
        ${lib.concatMapStrings (path: "Disallow: ${path}\n") (disallowed.enforced ++ disallowed.exempt)}
      '';

      # robots.txt patterns as one regex: * matches anything, and a trailing $ anchors the end
      robotsRegex =
        patterns:
        let
          toRegex =
            pattern:
            lib.concatMapStringsSep ".*" lib.escapeRegex (lib.splitString "*" (lib.removeSuffix "$" pattern))
            + lib.optionalString (lib.hasSuffix "$" pattern) "$";
        in
        "^(?:${lib.concatMapStringsSep "|" toRegex patterns})";

      # iocaine's AI crawler list, without the link previewers and search indexers on it
      aiRobots = pkgs.runCommand "ai-robots.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
        jq 'del(.facebookexternalhit, .Applebot, .Bravebot, .PetalBot)' \
          ${config.services.iocaine.package.src}/iocaine-label/assets/robots.json > $out
      '';
    in
    {
      kanidm.provision.systems.oauth2.${client} = {
        displayName = "Forgejo";
        originUrl = "https://${domain}/user/oauth2/${lib.escapeURL sourceName}/callback";
        originLanding = "https://${domain}";
        imageFile = "${cfg.package.data}/public/assets/img/favicon.svg";
        basicSecretFile = "/var/lib/kanidm-oauth2-secrets/${client}";
        preferShortUsername = true;
        scopeMaps.idm_all_persons = [
          "openid"
          "email"
          "profile"
        ];
      };

      forgejo = {
        enable = true;
        package = pkgs.forgejo; # Not LTS
        settings = {
          service = {
            ENABLE_INTERNAL_SIGNIN = false;
            ALLOW_ONLY_EXTERNAL_REGISTRATION = true;
          };
          oauth2_client.ENABLE_AUTO_REGISTRATION = true;
          repository = {
            GO_GET_CLONE_URL_PROTOCOL = "ssh";
            DISABLE_DOWNLOAD_SOURCE_ARCHIVES = true;
          };

          actions.DEFAULT_ACTIONS_URL = "github";
          admin.USER_DISABLED_FEATURES = "manage_password,deletion";

          server = {
            DOMAIN = domain;
            ROOT_URL = "https://${domain}";
            HTTP_ADDR = socket;
            PROTOCOL = "http+unix";

            START_SSH_SERVER = true;
            BUILTIN_SSH_SERVER_USER = "git";

            LANDING_PAGE = "explore";
          };

          federation.enable = true;
        };
      };

      caddy.package = pkgs.caddy.withPlugins {
        plugins = [ "github.com/mholt/caddy-ratelimit@v0.1.1-0.20260612195517-5625512f24f6" ];
        hash = "sha256-yGAm17xLjyGVPXuxHfFmaEBsYZf+BxPEF/YVSGAaDy0=";
      };

      caddy.virtualHosts."${domain}".extraConfig = ''
        # Every response sets this, so a browser navigating within the site always sends it back.
        # Crawlers claim same-origin navigation without it, as they drop cookies between requests
        header +Set-Cookie "seen=1; Path=/; Max-Age=31536000; Secure; HttpOnly; SameSite=Lax"
        @cookieless {
          header Sec-Fetch-Site same-origin
          header Sec-Fetch-Mode navigate
          not header_regexp Cookie "(^|;[[:space:]]*)seen="
        }

        # Bots fetching what robots.txt disallows, which link previews do too, so this is rate limited.
        # Browsers, logged in users and API clients are exempt
        @ignoresRobots {
          not header Sec-Fetch-Mode *
          not header Authorization *
          not header_regexp Cookie "(^|;[[:space:]]*)session="
          vars_regexp {uri} `${robotsRegex disallowed.enforced}`
          not vars_regexp {uri} `${robotsRegex disallowed.exempt}`
        }

        @iocaine method GET HEAD

        # route keeps this order; Caddy would otherwise run route before handle
        route {
          handle /robots.txt {
            root * ${robotsTxt}
            file_server
          }

          # Responds 429 past the limit
          rate_limit @ignoresRobots {
            zone ignores-robots {
              key {remote_host}
              events 30
              window 1m
            }
          }

          request_header -X-Iocaine-Decision
          request_header @cookieless X-Iocaine-Decision garbage

          reverse_proxy @iocaine unix/${iocaineSocket} {
            # Turns off iocaine's check for fake browsers, which also catches search engines claiming Chrome.
            # It's the only thing reading this. Fake browsers are left to the cookie check and the rate limit
            header_up X-Forwarded-Proto http
            @fallthrough status 421
            handle_response @fallthrough {
              reverse_proxy unix/${socket}
            }
          }
          reverse_proxy unix/${socket}
        }
      '';

      iocaine = {
        enable = true;
        settings = {
          server.default = {
            bind = iocaineSocket;
            unix-socket-access = "group";
            mode = "http";
            use.handler-from = "default";
          };
          handler.default = {
            language = "roto";
            config = {
              # Lets Caddy mark requests as garbage
              trusted-decision-header = "X-Iocaine-Decision";
              ai-robots-txt-path = "${aiRobots}";
            };
          };
        };
      };
    };

  systemd = {
    services = {
      forgejo = {
        requires = [ "kanidm-oauth2-secrets.service" ];
        wants = [
          "kanidm.service"
          "caddy.service"
        ];
        after = [
          "kanidm-oauth2-secrets.service"
          "kanidm.service"
          "caddy.service"
        ];
        serviceConfig = {
          MemoryHigh = "500M";
          MemoryMax = "600M";
          LoadCredential = "secret:${
            config.services.kanidm.provision.systems.oauth2.${client}.basicSecretFile
          }";
        };

        preStart = lib.mkAfter ''
          # So a failed list stops here, rather than adding a duplicate source
          set -o pipefail
          forgejo() { ${lib.getExe cfg.package} --config ${cfg.customDir}/conf/app.ini "$@"; }

          args=(
          	--name ${lib.escapeShellArg sourceName}
          	--provider openidConnect
          	--key ${client}
          	--secret "$(< "$CREDENTIALS_DIRECTORY/secret")"
          	--auto-discover-url ${config.services.kanidm.server.settings.origin}/oauth2/openid/${client}/.well-known/openid-configuration
          	--scopes openid --scopes email --scopes profile
          )

          # Columns are separated by tabs
          id=$(forgejo admin auth list | ${lib.getExe pkgs.gawk} -F '\t+' -v name=${lib.escapeShellArg sourceName} '$2 == name { print $1 }')
          if [ -n "$id" ]; then
          	forgejo admin auth update-oauth --id "$id" "''${args[@]}"
          else
          	forgejo admin auth add-oauth "''${args[@]}"
          fi
        '';
      };
    };
    sockets.forgejo = {
      requiredBy = [ "forgejo.service" ];
      wantedBy = [ "sockets.target" ];

      listenStreams = [
        (toString config.services.forgejo.settings.server.SSH_PORT)
      ];
    };
  };
}
