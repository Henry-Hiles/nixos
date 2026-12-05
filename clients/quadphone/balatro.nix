{ pkgs, steamIcon, ... }:
{
  # Balatro is a LÖVE game: the Windows exe is love.exe with the game zipped onto the end. So unpack the game from it
  # and run it on a native LÖVE, with nixpkgs' balatro package's patches (that package needs the exe in the store)
  games.balatro = {
    desktopName = "Balatro";
    comment = "Poker roguelike";
    # The Joker Steam puts on the desktop. Only 32px, but pixel art, so scaled up unsmoothed
    icon = steamIcon {
      app = 2379780;
      hash = "47c0208df70705722e161e2eed1a5b481be22968";
      sha256 = "sha256-xWX4+Usm1sS4iOJTTFolfzuVbdECpOW3yppmqS5zgZg=";
      size = 32;
      scale = 8;
    };
    depot = {
      app = 2379780;
      depot = 2379781;
      os = "windows";
      files = [ "Balatro.exe" ];
    };
    env.SDL_VIDEO_WAYLAND_SCALE_TO_DISPLAY = "1";
    runtimeInputs = with pkgs; [
      love
      p7zip
      gnused
    ];
    launch = ''
      exe="$GAME_DIR/Balatro.exe"
      if [ ! -f "$exe" ]; then
        notify-send -a Balatro -u critical "Balatro isn't installed" \
          "Run balatro in a terminal to log in to Steam and download it"
        exit 1
      fi

      game="''${XDG_CACHE_HOME:-$HOME/.cache}/balatro"
      if [ ! "$game/.unpacked" -nt "$exe" ]; then
        rm -rf "$game"
        7z x "$exe" -o"$game" -y > /dev/null
        # The Xbox build keeps it under assets
        if [ -d "$game/assets" ]; then
          mv "$game/assets/"* "$game/"
          rmdir "$game/assets"
        fi
        # Stands in for the store builds' love.platform bridge
        cp ${pkgs.path}/pkgs/by-name/ba/balatro/bridge_detour.lua "$game/"
        for file in main.lua engine/load_manager.lua engine/save_manager.lua; do
          if [ -f "$game/$file" ]; then
            sed -i '1i require("bridge_detour")' "$game/$file"
          fi
        done
        # Linux settings, as for the other desktops
        sed -i "/if love.system.getOS() == 'Nintendo Switch' then/i \\
          if love.system.getOS() == 'Linux' then\\
            self.F_SAVE_TIMER = 5\\
            self.F_DISCORD = true\\
            self.F_ENGLISH_ONLY = false\\
          end" "$game/globals.lua"
        touch "$game/.unpacked"
      fi

      # A landscape game: turn the screen while it runs
      niri msg output DSI-1 transform 90
      trap 'niri msg output DSI-1 transform normal' EXIT
      love "$game" "$@"
    '';
  };
}
