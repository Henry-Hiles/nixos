{ pkgs, ... }:
{
  # A web game in an Electron shell on Steam (Windows only), so run its web files on a native Electron. Its main script
  # copes with Steam's x86/Windows-only greenworks module failing to load (it plays offline then)
  games.cookie-clicker = {
    desktopName = "Cookie Clicker";
    comment = "Bake cookies";
    # The game's own transparent cookie (its Steam icon is only 32px)
    icon = pkgs.fetchurl {
      url = "https://orteil.dashnet.org/cookieclicker/img/icon.png";
      name = "cookie-clicker.png";
      hash = "sha256-1SHC9FGUzBsPQKMvbSDbzYrBfFryounAZFQ8HanIlT0=";
    };
    depot = {
      app = 1454400;
      depot = 1454401;
      os = "windows";
      # Only the web game, not the Windows Electron around it. Saves go in resources/app/save
      files = [ "regex:^resources/app/" ];
    };
    runtimeInputs = [ pkgs.electron ];
    launch = ''
      app="$GAME_DIR/resources/app"
      if [ ! -f "$app/start.js" ]; then
        notify-send -a "Cookie Clicker" -u critical "Cookie Clicker isn't installed" \
          "Run cookie-clicker in a terminal to log in to Steam and download it"
        exit 1
      fi
      exec electron "$app" "$@"
    '';
  };
}
