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

      # Forgejo's default robots.txt, plus issue and pull request searches
      robotsTxt = pkgs.writeTextDir "robots.txt" ''
        User-agent: *
        Disallow: /explore/*?*
        Disallow: /repo/create
        Disallow: /repo/migrate
        Disallow: /org/create
        Disallow: /*/*/fork
        Disallow: /*/*/watchers
        Disallow: /*/*/stargazers
        Disallow: /*/*/forks
        Disallow: /*/*/src/
        Disallow: /*/*/blame/
        Disallow: /*/*/commit/
        Disallow: /*/*/commits/
        Disallow: /*/*/tags
        Disallow: /*/*/graph
        Disallow: /*/*/branches
        Disallow: /*/*/compare
        Disallow: /*/*/lastcommit/
        Disallow: /*/*/activity
        Disallow: /*/*/activity_author_data
        Disallow: /*/*/actions
        Disallow: /*/*/projects
        Disallow: /*/*/labels
        Disallow: /*/*/milestones
        Disallow: /*/*/find/
        Disallow: /*/*/tree-list/
        Disallow: /*/*/search/
        Disallow: /*/-/code
        Disallow: /*/*/issues/new
        Disallow: /*/*/issues?*
        Disallow: /*/*/pulls?*
        Disallow: /*/*/pulls/*/files
        Disallow: /*/*/pulls/*/commits
        Disallow: /*/*/archive/
        Disallow: /*lang=*
        Disallow: /*redirect_to=*
        Disallow: /*tab=*
        Disallow: /*q=*
        Disallow: /*sort=*
        Disallow: /*repo-search-archived=*
        Disallow: /api/
        Disallow: /avatars/
        Disallow: /user/
        Disallow: /swagger.*.json
        Disallow: /*/*/raw/
        Disallow: /*/*/media/
        Disallow: /*/*/rss/branch/
        Disallow: /*/*/atom/branch/
        Disallow: /attachments/
        Disallow: /*/*/attachments/
        Disallow: /*/*/issues/*/attachments/
        Disallow: /*/*/pulls/*/attachments/
        Disallow: /*/*/releases/attachments
        Disallow: /*/*/releases/download
        Disallow: /*.bundle$
        Disallow: /*.patch$
        Disallow: /*.diff$
        Disallow: /*.atom$
        Disallow: /*.rss$
      '';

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
        # Not LTS. TODO: Drop the override once nixpkgs has >= 17.0.5
        package = pkgs.callPackage (import (pkgs.path + "/pkgs/by-name/fo/forgejo/generic.nix") {
          version = "17.0.5";
          hash = "sha256-tl0CDBu7p/Ndjc7LrG38OTzF9ZZL/vLapU+MQNmC8o0=";
          npmDepsHash = "sha256-DpKuQ+jVijX0BdldFjkS+8nseJ5DXR4xw+PHGBwHKLQ=";
          vendorHash = "sha256-ijZs27g3zv1ND1dcxhEzAZSoZWcOP0OTI7lvqhRNrwA=";
        }) { };
        settings = {
          service = {
            ENABLE_INTERNAL_SIGNIN = false;
            ALLOW_ONLY_EXTERNAL_REGISTRATION = true;
          };
          repository = {
            GO_GET_CLONE_URL_PROTOCOL = "ssh";
            DISABLE_DOWNLOAD_SOURCE_ARCHIVES = true;
          };

          # Caddy already logs every request
          log."logger.router.MODE" = "";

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
        };
      };

      caddy.virtualHosts."${domain}".extraConfig = ''
        # Trees, blame, history and raw files at a pinned commit are the most expensive pages, and what
        # scrapers crawl endlessly, so they need a login. Branches and single commits (link previews) stay public
        @pinned path_regexp ^/[^/]+/[^/]+/(src|blame|commits|raw)/commit/
        @iocaine method GET HEAD

        # route keeps this order; Caddy would otherwise run route before handle
        route {
          handle /robots.txt {
            root * ${robotsTxt}
            file_server
          }

          # Forgejo redirects anyone not logged in away from this page
          forward_auth @pinned unix/${socket} {
            uri /notifications/new
            @anonymous status 3xx 4xx
            handle_response @anonymous {
              redir * /user/login?redirect_to={http.request.uri.path}
            }
          }

          # iocaine feeds garbage to AI crawlers. It answers 421 to let anything else through to Forgejo
          reverse_proxy @iocaine unix/${iocaineSocket} {
            # Turns off iocaine's check for fake browsers, which also catches search engines claiming Chrome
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
            config.ai-robots-txt-path = "${aiRobots}";
          };
        };
      };
    };

  users.groups.iocaine = { };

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
