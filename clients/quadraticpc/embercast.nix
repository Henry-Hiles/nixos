{ pkgs, ... }:
let
  # Embercast ships only an Inno Setup 7 installer (too new for innoextract) and releases near-daily, so rather than pin
  # it in the store, install it into its own umu prefix. Its in-game updater hands the install off to a PowerShell
  # script, which Wine's stub powershell.exe never runs, so install the latest release here before launching instead
  embercast = pkgs.writeShellApplication {
    name = "embercast";
    runtimeInputs = with pkgs; [
      umu-launcher
      curl
      jq
    ];
    text = ''
      prefix="''${XDG_DATA_HOME:-$HOME/.local/share}/embercast"
      # Proton can't launch the installer from /tmp, so keep it in a cache dir under $HOME
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}/embercast"
      mkdir -p "$cache"
      export WINEPREFIX="$prefix"
      export GAMEID=umu-default
      export PROTONPATH=${pkgs.proton-ge-bin.steamcompattool}
      # Keep a log of the last run, the game's own Player.log stops dead when it crashes
      export PROTON_LOG=1 PROTON_LOG_DIR="$cache"

      # No network means no update, not no game
      if latest=$(curl -fsS --max-time 15 https://embercastgame.com/api/releases | jq -re .release.version) &&
        [ "$latest" != "$(cat "$prefix/embercast-version" 2>/dev/null)" ]; then
        setup="$cache/EmbercastArena-Setup-$latest.exe"
        echo "Downloading Embercast $latest..."
        # The download host breaks HTTP/2 mid-transfer, so use HTTP/1.1 and resume partial downloads
        curl -fL --http1.1 --retry 5 --retry-all-errors -C - --progress-bar \
          -o "$setup.part" "https://embercastgame.com/downloads/$latest/EmbercastArena-Setup.exe"
        mv "$setup.part" "$setup"
        umu-run "$setup" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CURRENTUSER
        rm "$setup"
        echo "$latest" > "$prefix/embercast-version"
      fi

      cd "$prefix/drive_c/users/steamuser/AppData/Local/Programs/Embercast"
      exec umu-run "Embercast Arena.exe" "$@"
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
