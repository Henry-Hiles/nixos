{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.steam-gamescope;
  steam = lib.getExe cfg.package;
in
{
  options.programs.steam-gamescope = {
    enable = lib.mkEnableOption "wrapping Steam's commands so everything (including the desktop files Steam creates for games) launches inside gamescope";

    package = lib.mkOption {
      type = lib.types.package;
      default = config.programs.steam.package;
      defaultText = lib.literalExpression "config.programs.steam.package";
      description = "The Steam launcher to wrap.";
    };

    commands = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "steam" ];
      description = "Commands to shadow with the wrapper, e.g. the ones desktop files run.";
    };

    gamescopeArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra gamescope arguments, before `--steam`.";
    };

    steamArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "-tenfoot"
        "-pipewire-dmabuf"
      ];
      description = "Arguments for Steam when the wrapper starts it.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = map (
      name:
      lib.hiPrio (
        pkgs.writeShellScriptBin name ''
          # If steam is already running, just hand the args (e.g. steam://rungameid/...) to it
          pid=$(cat "$HOME/.steam/steam.pid" 2>/dev/null)
          if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            exec ${steam} "$@"
          fi

          exec gamescope ${lib.escapeShellArgs cfg.gamescopeArgs} --steam -- ${steam} ${lib.escapeShellArgs cfg.steamArgs} "$@"
        ''
      )
    ) cfg.commands;
  };
}
