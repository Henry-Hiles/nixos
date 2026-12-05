{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

  # Keeps a Steam depot up to date in $GAME_DIR with DepotDownloader. The first run has to be from a terminal: it asks
  # for the Steam username (shared by every game), then DepotDownloader asks for the password and Steam Guard code and
  # keeps a token (shared too, in its own storage)
  depotUpdate =
    name: depot:
    let
      fileList = pkgs.writeText "${name}-files" (lib.concatLines depot.files);
    in
    ''
      config="''${XDG_CONFIG_HOME:-$HOME/.config}/depotdownloader"
      mkdir -p "$GAME_DIR" "$config"
      user=$(cat "$config/username" 2>/dev/null || true)
      if [ -t 0 ] && [ -z "$user" ]; then
        read -rp "Steam username: " user
        printf '%s\n' "$user" > "$config/username"
      fi
      if [ -z "$user" ]; then
        echo "Not logged in to Steam: run ${name} in a terminal" >&2
        exit 1
      fi
      args=(-app ${toString depot.app} -depot ${toString depot.depot} -os ${depot.os} -dir "$GAME_DIR"
        ${
          lib.optionalString (depot.files != null) "-filelist ${fileList}"
        } -username "$user" -remember-password)

      # Leave a terminal untouched: its line prompts (Steam Guard) fail once its output goes to a pipe
      if [ -t 0 ]; then
        exec DepotDownloader "''${args[@]}"
      fi

      # It logs in and checks every file each time, printing a percentage per file even when nothing changed. It only
      # fetches a manifest when there is a new version though (else "Already have manifest"), so open the progress
      # window then, and feed it percentages from there on
      progress() {
        local updating=""
        while IFS= read -r line; do
          case "$line" in
            "Downloading depot "*" manifest"*)
              announce
              updating=1
              ;;
          esac
          if [ -n "$updating" ] && [[ $line =~ ^\ *([0-9]+)\.[0-9]+%\  ]]; then
            percentage=$((10#''${BASH_REMATCH[1]}))
            echo $((percentage < 100 ? percentage : 99)) >&3
          fi
        done
      }
      # Without a terminal a login prompt has to fail, not wait forever. tee >(…) rather than tee /dev/stderr: from a
      # desktop entry, stderr is the journal's socket, which can't be reopened by path
      set +o pipefail
      DepotDownloader "''${args[@]}" < /dev/null 2>&1 | tee >(cat >&2) | progress
      status=''${PIPESTATUS[0]}
      set -o pipefail
      exit "$status"
    '';

  # Each game gets a launcher (and desktop entry) that updates it first, then starts it. Windows games (those with a
  # prefix) run in their own umu prefix with GE-Proton
  mkLauncher =
    name: game:
    let
      title = game.desktopName;
      wine = game.prefix != null;
      exports = lib.concatLines (
        lib.mapAttrsToList (var: value: ''export ${var}="${value}"'') (
          lib.optionalAttrs wine {
            WINEPREFIX = game.prefix;
            GAMEID = game.gameId;
            PROTONPATH = "${pkgs.proton-ge-bin.steamcompattool}";
          }
          // lib.optionalAttrs (game.depot != null) { GAME_DIR = game.depot.dir; }
          // game.env
        )
      );
      runtimeInputs =
        lib.optional wine pkgs.umu-launcher
        ++ [ pkgs.libnotify ]
        ++ lib.optional (game.depot != null) pkgs.depotdownloader
        ++ game.runtimeInputs;

      # A separate script, so errexit holds inside it while its caller carries on when it fails
      update = pkgs.writeShellApplication {
        name = "${name}-update";
        runtimeInputs =
          runtimeInputs
          ++ (with pkgs; [
            zenity
            coreutils
            gnugrep
            gnused
          ]);
        text = ''
          # Usually launched from a desktop entry, so show a window while an update holds up the launch. Percentages
          # written to fd 3 move its bar, "# text" lines change its label, and it closes when this script exits
          # shellcheck disable=SC2329 # not every game uses it
          announce() {
            exec 3> >(zenity --progress --title="${title}" --text="Updating ${title}..." --width=400 --auto-close --no-cancel)
          }
          # Pulls percentages out of progress output (curl's bar, legendary's log) for fd 3, held under 100 so the
          # window stays up until the whole update is done
          # shellcheck disable=SC2329 # not every game uses it
          percent() {
            stdbuf -o0 tr '\r' '\n' | grep --line-buffered -oE '[0-9]+\.[0-9]+%' | sed -u 's/\..*//; s/^100$/99/'
          }
          ${game.update}
        '';
      };
    in
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = ''
        ${exports}
        ${lib.getExe update} || notify-send -a "${title}" -u critical "${title} update failed"
        ${game.launch}
      '';
    };
in
{
  options.games = mkOption {
    default = { };
    type = types.attrsOf (
      types.submodule (
        { name, config, ... }:
        {
          config.update = lib.mkIf (config.depot != null) (lib.mkDefault (depotUpdate name config.depot));
          options = {
            desktopName = mkOption { type = types.str; };
            depot = mkOption {
              default = null;
              description = "A Steam depot to keep up to date in $GAME_DIR with DepotDownloader, which writes the update script.";
              type = types.nullOr (
                types.submodule {
                  options = {
                    app = mkOption { type = types.int; };
                    depot = mkOption { type = types.int; };
                    os = mkOption {
                      type = types.enum [
                        "linux"
                        "windows"
                        "macos"
                      ];
                      default = "linux";
                    };
                    files = mkOption {
                      type = types.nullOr (types.listOf types.str);
                      default = null;
                      description = "DepotDownloader file list (paths, or regex: patterns) to fetch only part of the depot.";
                    };
                    dir = mkOption {
                      type = types.str;
                      default = "\${XDG_DATA_HOME:-$HOME/.local/share}/${name}";
                      description = "Install directory, as a shell expression; exported as GAME_DIR.";
                    };
                  };
                }
              );
            };
            comment = mkOption {
              type = types.nullOr types.str;
              default = null;
            };
            icon = mkOption {
              type = types.nullOr (types.either types.str types.path);
              default = null;
            };
            prefix = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "Wine prefix, as a shell expression. Null for a native game, which gets no umu/Proton setup.";
            };
            gameId = mkOption {
              type = types.str;
              default = "umu-default";
              description = "umu GAMEID, picks the protonfixes applied.";
            };
            env = mkOption {
              type = types.attrsOf types.str;
              default = { };
              description = "Extra environment, values are shell expressions.";
            };
            runtimeInputs = mkOption {
              type = types.listOf types.package;
              default = [ ];
            };
            update = mkOption {
              type = types.lines;
              default = "";
              description = "Brings the game up to date: when there is an update, calls `announce`, then feeds progress to fd 3 (e.g. through `percent`).";
            };
            launch = mkOption {
              type = types.lines;
              description = "Starts the game, typically through `gamescope -- umu-run`.";
            };
          };
        }
      )
    );
  };

  config.environment.systemPackages = lib.concatLists (
    lib.mapAttrsToList (name: game: [
      (mkLauncher name game)
      (pkgs.makeDesktopItem {
        inherit name;
        inherit (game) desktopName comment icon;
        exec = name;
        categories = [ "Game" ];
      })
    ]) config.games
  );
}
