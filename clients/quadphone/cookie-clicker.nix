{ pkgs, ... }:
{
  # A web game in an Electron shell on Steam (Windows only), so run its web files on a native Electron. Its main script
  # copes with Steam's x86/Windows-only greenworks module failing to load (it plays offline then)
  games.cookie-clicker = {
    desktopName = "Cookie Clicker";
    comment = "Bake cookies";
    icon = pkgs.fetchurl {
      url = "https://cdn.cloudflare.steamstatic.com/steamcommunity/public/images/apps/1454400/e0c68bbdb2813528f0802ef6751655e33a42c9bb.jpg";
      name = "cookie-clicker.jpg";
      hash = "sha256-V/JGxSlbXgKFD2KPXMmfp9qQtItVAr0ikH44Yi8NruM=";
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
