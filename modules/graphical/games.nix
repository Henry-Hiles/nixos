{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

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
          // game.env
        )
      );
      runtimeInputs =
        lib.optional wine pkgs.umu-launcher
        ++ [ pkgs.libnotify ]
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
          announce() {
            exec 3> >(zenity --progress --title="${title}" --text="Updating ${title}..." --width=400 --auto-close --no-cancel)
          }
          # Pulls percentages out of progress output (curl's bar, legendary's log) for fd 3, held under 100 so the
          # window stays up until the whole update is done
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
      types.submodule {
        options = {
          desktopName = mkOption { type = types.str; };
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
