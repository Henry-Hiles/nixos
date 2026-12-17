{ pkgs, ... }:
{
  # Embercast ships only an Inno Setup 7 installer (too new for innoextract) and releases near-daily, so rather than pin
  # it in the store, install it into its own prefix. Its in-game updater hands the install off to a PowerShell script,
  # which Wine's stub powershell.exe never runs, so install the latest release here before launching instead
  games.embercast = {
    desktopName = "Embercast";
    comment = "A wizard sport played in the air";
    prefix = "\${XDG_DATA_HOME:-$HOME/.local/share}/embercast";
    env = {
      # Keep a log of the last run, the game's own Player.log stops dead when it crashes
      PROTON_LOG = "1";
      PROTON_LOG_DIR = "\${XDG_CACHE_HOME:-$HOME/.cache}/embercast";
    };
    runtimeInputs = with pkgs; [
      curl
      jq
    ];
    update = ''
      # Proton can't launch the installer from /tmp, so download it next to the logs
      mkdir -p "$PROTON_LOG_DIR"
      # No network means no update, not no game
      latest=$(curl -fsS --max-time 15 https://embercastgame.com/api/releases | jq -re .release.version) || exit 0
      # Only move forward, so a newer beta build stays installed until stable catches up with it
      installed=$(cat "$WINEPREFIX/embercast-version" 2>/dev/null) || installed=v0
      [ "$(printf '%s\n' "''${installed#v}" "''${latest#v}" | sort -V | tail -n1)" != "''${installed#v}" ] || exit 0

      announce
      setup="$PROTON_LOG_DIR/EmbercastArena-Setup-$latest.exe"
      # The download host breaks HTTP/2 mid-transfer, so use HTTP/1.1 and resume partial downloads
      curl -fL --http1.1 --retry 5 --retry-all-errors -C - --progress-bar \
        -o "$setup.part" "https://embercastgame.com/downloads/$latest/EmbercastArena-Setup.exe" 2>&1 |
        tee /dev/stderr | percent >&3
      mv "$setup.part" "$setup"
      echo "# Installing Embercast $latest..." >&3
      umu-run "$setup" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CURRENTUSER
      rm "$setup"
      echo "$latest" > "$WINEPREFIX/embercast-version"
    '';
    launch = ''
      cd "$WINEPREFIX/drive_c/users/steamuser/AppData/Local/Programs/Embercast"
      exec gamescope -- umu-run "Embercast Arena.exe" "$@"
    '';
  };
}
