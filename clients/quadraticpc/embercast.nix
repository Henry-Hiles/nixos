{ pkgs, ... }:
let
  # Embercast ships only an Inno Setup 7 installer (too new for innoextract) behind a "latest" link, releases near-daily
  # and updates itself in-game, so rather than pin it in the store, install it into its own umu prefix on first launch
  embercast = pkgs.writeShellApplication {
    name = "embercast";
    runtimeInputs = with pkgs; [
      umu-launcher
      curl
      findutils
    ];
    text = ''
      prefix="''${XDG_DATA_HOME:-$HOME/.local/share}/embercast"
      export WINEPREFIX="$prefix"
      export GAMEID=umu-default
      export PROTONPATH=${pkgs.proton-ge-bin.steamcompattool}

      # The game's folder is the one holding Unity's crash handler, the game exe sits beside it
      find_exe() {
        local handler
        handler=$(find "$prefix/drive_c" -path "$prefix/drive_c/windows" -prune -o -iname UnityCrashHandler64.exe -print -quit 2>/dev/null)
        [ -n "$handler" ] || return 1
        find "$(dirname "$handler")" -maxdepth 1 -iname '*.exe' ! -iname 'UnityCrashHandler*' ! -iname 'unins*' -print -quit
      }

      if ! exe=$(find_exe) || [ -z "$exe" ]; then
        # Proton can't launch the installer from /tmp, so keep it in a cache dir under $HOME
        cache="''${XDG_CACHE_HOME:-$HOME/.cache}/embercast"
        setup="$cache/EmbercastArena-Setup.exe"
        mkdir -p "$cache"
        if [ ! -f "$setup" ]; then
          echo "Downloading Embercast..."
          # The download host breaks HTTP/2 mid-transfer, so use HTTP/1.1 and resume partial downloads
          curl -fL --http1.1 --retry 5 --retry-all-errors -C - --progress-bar \
            -o "$setup.part" https://embercastgame.com/downloads/latest/windows
          mv "$setup.part" "$setup"
        fi
        umu-run "$setup" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CURRENTUSER
        rm -f "$setup"
        exe=$(find_exe) || { echo "Embercast installed, but its exe wasn't found in $prefix" >&2; exit 1; }
      fi

      cd "$(dirname "$exe")"
      exec umu-run "$exe" "$@"
    '';
  };
in
{
  environment.systemPackages = [
    embercast
    (pkgs.makeDesktopItem {
      name = "embercast";
      desktopName = "Embercast";
      comment = "A wizard sport played in the air";
      exec = "embercast";
      categories = [ "Game" ];
    })
  ];
}
