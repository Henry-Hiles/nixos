{ pkgs, ... }:
let
  # Pocket City on PC is a Phaser web game in an Electron shell, and the Windows build is the only one on Steam. Its
  # web files run in a native Electron, so fetch just those and run them without Wine or FEX. Steam features are lost:
  # its x86/Windows-only Steam modules get stand-ins
  app = pkgs.linkFarm "pocket-city-electron" {
    # Same name as the game's own, so saves land in ~/.config/Pocket City either way
    "package.json" = pkgs.writeText "package.json" (
      builtins.toJSON {
        name = "pocket-city";
        productName = "Pocket City";
        main = "main.js";
      }
    );
    "main.js" = pkgs.writeText "main.js" ''
      // Runs Pocket City's own Electron main, with stand-ins for its Steam modules. No game files are changed
      const Module = require('module');
      const path = require('path');
      const { app } = require('electron');

      const gameDir = process.env.POCKETCITY_DIR;
      const client = {
        localplayer: { getName: () => 'offline' },
        achievement: { activate: () => false, isActivated: () => false },
      };
      const stubs = {
        'steamworks.js': { init: () => client, electronEnableSteamOverlay: () => {} },
        greenworks: { init: () => false },
      };
      const load = Module._load;
      Module._load = function (request, ...rest) {
        if (Object.prototype.hasOwnProperty.call(stubs, request)) return stubs[request];
        return load.call(this, request, ...rest);
      };

      // The game's main finds cdv-electron-preload.js through app.getAppPath()
      app.getAppPath = () => gameDir;

      // The desktop build assumes a mouse. Its hover effects read game.input.activePointer, which is null on a
      // touchscreen until the first touch, so skip them until then. And it finds the touched tile from
      // game.input.mousePointer, which a dragging finger never moves, so roads couldn't be drawn: use the active
      // pointer (touch, or the mouse) instead, with the same offsets
      const pagePatch = `
        if (window.DesktopInputEffects) {
          const update = DesktopInputEffects.prototype.updateHoverEffects;
          DesktopInputEffects.prototype.updateHoverEffects = function () {
            if (!this.city.game.input.activePointer) return;
            return update.call(this);
          };
        }
        if (window.Grid && Grid.currentHoverPointer) {
          Grid.currentHoverPointer = function (city, tileSize, offsetYTilesize) {
            if (tileSize === void 0) tileSize = Tile.TILE_WIDTH;
            if (offsetYTilesize === void 0) offsetYTilesize = 0;
            const input = city.game.input;
            const pointer = input.activePointer || input.mousePointer;
            const percentApplyOffset = 0.4 + 0.6 * ((city.scale.x - 0.15) / (4.5 - 0.15));
            const worldX = pointer.worldX + 20 * percentApplyOffset;
            const worldY = pointer.worldY + 10 * percentApplyOffset + (tileSize > 1 ? 20 * percentApplyOffset : 0);
            return Utils.toPosition(worldX / city.scale.x, worldY / city.scale.y - offsetYTilesize * tileSize);
          };
        }
      `;
      app.on('web-contents-created', (_, contents) => {
        contents.on('dom-ready', () => contents.executeJavaScript(pagePatch).catch(e => console.error('patch:', e)));
      });

      require(path.join(gameDir, 'cdv-electron-main.js'));
    '';
  };

  # Only the web game, not the Windows Electron around it
  fileList = pkgs.writeText "pocket-city-files" "regex:^resources/app/";
in
{
  games.pocket-city = {
    desktopName = "Pocket City";
    comment = "City building game";
    icon = pkgs.fetchurl {
      url = "https://cdn.cloudflare.steamstatic.com/steamcommunity/public/images/apps/2004440/a698e14cf01da76ed19f912f936ea6d3018a409c.jpg";
      name = "pocket-city.jpg";
      hash = "sha256-XCam5u9xs00Pdq7jpfMZPEj8MNmxy5UIgnm5t9z+008=";
    };
    env = {
      POCKET_CITY_HOME = "\${XDG_DATA_HOME:-$HOME/.local/share}/pocket-city";
      POCKET_CITY_CONFIG = "\${XDG_CONFIG_HOME:-$HOME/.config}/pocket-city";
    };
    runtimeInputs = with pkgs; [
      depotdownloader
      electron
    ];
    update = ''
      mkdir -p "$POCKET_CITY_HOME" "$POCKET_CITY_CONFIG"
      user=$(cat "$POCKET_CITY_CONFIG/steam-username" 2>/dev/null || true)
      if [ -t 0 ] && [ -z "$user" ]; then
        read -rp "Steam username: " user
        printf '%s\n' "$user" > "$POCKET_CITY_CONFIG/steam-username"
      fi
      if [ -z "$user" ]; then
        echo "Not logged in to Steam: run pocket-city in a terminal" >&2
        exit 1
      fi
      args=(-app 2004440 -depot 2004441 -os windows -dir "$POCKET_CITY_HOME" -filelist ${fileList}
        -username "$user" -remember-password)

      # From a terminal: DepotDownloader asks for the password and Steam Guard code, then keeps a token. Leave it the
      # terminal untouched, its line prompts fail once its output goes to a pipe
      if [ -t 0 ]; then
        exec DepotDownloader "''${args[@]}"
      fi

      # It always logs in and compares manifests, but only prints percentages when it downloads something, so open
      # the progress window at the first one
      progress() {
        if read -r first; then
          announce
          echo "$first" >&3
          cat >&3
        fi
      }
      # Without a terminal a login prompt has to fail, not wait forever
      set +o pipefail
      DepotDownloader "''${args[@]}" < /dev/null 2>&1 | tee /dev/stderr | percent | progress
      status=''${PIPESTATUS[0]}
      set -o pipefail
      exit "$status"
    '';
    launch = ''
      export POCKETCITY_DIR="$POCKET_CITY_HOME/resources/app"
      if [ ! -f "$POCKETCITY_DIR/index.html" ]; then
        notify-send -a "Pocket City" -u critical "Pocket City isn't installed" \
          "Run pocket-city in a terminal to log in to Steam and download it"
        exit 1
      fi
      exec electron ${app} "$@"
    '';
  };
}
