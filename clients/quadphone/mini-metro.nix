{ pkgs, ... }:
{
  # The x86_64 Linux build, through the host's FEX (programs.steam-arm64.hostBinfmt) without a Steam client
  games.mini-metro = {
    desktopName = "Mini Metro";
    comment = "Design the subway map for a growing city";
    icon = pkgs.fetchurl {
      url = "https://cdn.cloudflare.steamstatic.com/steamcommunity/public/images/apps/287980/1b389229474bb7112d0f0b8189b1cbe4ff8f14b5.jpg";
      name = "mini-metro.jpg";
      hash = "sha256-lUF6l+BT/SsgsH84Uyp3hUbL78GAMDK4k3fyy68hjeg=";
    };
    depot = {
      app = 287980;
      depot = 287983;
    };
    runtimeInputs = [ pkgs.gamescope ];
    launch = ''
      cd "$GAME_DIR"
      if [ ! -f "Mini Metro" ]; then
        notify-send -a "Mini Metro" -u critical "Mini Metro isn't installed" \
          "Run mini-metro in a terminal to log in to Steam and download it"
        exit 1
      fi
      # The depot doesn't mark it executable, the Steam client does that from the launch config
      chmod +x "Mini Metro"
      # Its Steam library would otherwise try to restart it through a Steam client
      export SteamAppId=287980
      # Fullscreen only takes resolutions from Unity's list, which under gamescope stops at 1024x768 (stretched to the
      # portrait panel). A window isn't checked against it, just capped at the desktop, and gamescope fills the screen
      # with it. Unity on Wayland can't scale, so keep it off niri's socket and on gamescope's X server
      exec gamescope -f --default-touch-mode 4 -W 1080 -H 2340 -w 1080 -h 2340 -- \
        env -u WAYLAND_DISPLAY "./Mini Metro" -fullscreen 0 -width 1080 -height 2340 "$@"
    '';
  };
}
