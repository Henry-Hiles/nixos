{ pkgs, ... }:
let
  run = pkgs.writeShellApplication {
    name = "sobosuba-run";
    runtimeInputs = with pkgs; [
      coreutils
      xdotool
    ];
    text = ''
      # The x86 Vulkan loader looks for drivers in XDG_DATA_DIRS, which on NixOS doesn't have the rootfs' /usr/share,
      # so name its x86 Turnip
      VK_DRIVER_FILES=/usr/share/vulkan/icd.d/freedreno_icd.x86_64.json ./sobosuba.x86_64 "$@" &

      # Godot misses gamescope resizing it to fullscreen here (a startup race that went the other way under Steam's
      # runtime) and keeps drawing at its starting size, a strip at the top of the screen. Resizing it once it's up
      # gets it the event
      if window=$(timeout 120 xdotool search --sync --classname Godot_Engine | head -n 1); then
        sleep 5
        xdotool windowsize "$window" 1080 2339
        sleep 1
        xdotool windowsize "$window" 1080 2340
      fi
      wait
    '';
  };
in
{
  # The x86_64 Linux build (Godot), through the host's FEX. On niri's Wayland it hangs at startup under FEX, so it gets
  # gamescope's X server like Mini Metro
  games.sobosuba = {
    desktopName = "sobosuba";
    comment = "Merge falling blobs";
    # Its Steam client icon is broken, and the game data isn't readable, so this is the icon the game gives its window
    # (_NET_WM_ICON), scaled down from 1024px
    icon = ./sobosuba.png;
    depot = {
      app = 1946560;
      depot = 1946562;
    };
    runtimeInputs = [ pkgs.gamescope ];
    launch = ''
      cd "$GAME_DIR"
      if [ ! -f sobosuba.x86_64 ]; then
        notify-send -a sobosuba -u critical "sobosuba isn't installed" \
          "Run sobosuba in a terminal to log in to Steam and download it"
        exit 1
      fi
      # The depot doesn't mark it executable, the Steam client does that from the launch config
      chmod +x sobosuba.x86_64
      exec gamescope -f --default-touch-mode 4 -W 1080 -H 2340 -w 1080 -h 2340 -- \
        env -u WAYLAND_DISPLAY ${pkgs.lib.getExe run} "$@"
    '';
  };
}
