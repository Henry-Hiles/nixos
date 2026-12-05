{ pkgs, ... }:
{
  # The x86_64 Linux build (Godot), through the host's FEX. On niri's Wayland it hangs setting up its Vulkan surface
  # under FEX, so it gets gamescope's X server like Mini Metro
  games.sobosuba = {
    desktopName = "sobosuba";
    comment = "Merge falling blobs";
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
      # The x86 Vulkan loader looks for drivers in XDG_DATA_DIRS, which on NixOS doesn't have the rootfs' /usr/share, so
      # name its x86 Turnip. Only for the game: gamescope is aarch64 and can't load it
      exec gamescope -f --default-touch-mode 4 -W 1080 -H 2340 -w 1080 -h 2340 -- \
        env -u WAYLAND_DISPLAY VK_DRIVER_FILES=/usr/share/vulkan/icd.d/freedreno_icd.x86_64.json ./sobosuba.x86_64 "$@"
    '';
  };
}
