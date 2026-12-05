{ pkgs, steamIcon, ... }:
let
  # Unity only has a Mac and a Windows build of the collection. It's a Mono build though, so its data runs on the Linux
  # player of the same Unity version, through FEX. The Mac data rather than the Windows one: that only has Direct3D
  # shaders
  player =
    pkgs.runCommand "unity-linux-player-2019.2.6f1"
      {
        nativeBuildInputs = [ pkgs.p7zip ];
        src = pkgs.fetchurl {
          url = "https://download.unity3d.com/download_unity/fe82a0e88406/TargetSupportInstaller/UnitySetup-Linux-Support-for-Editor-2019.2.6f1.exe";
          hash = "sha256-IMrUncD8gZTLBX8Ea+hZOofYiYxNHyvIJ8WFTuY7F3k=";
        };
      }
      ''
        7z x -oinstaller "$src" > /dev/null
        variation='installer/$INSTDIR$_59_/Variations/linux64_withgfx_nondevelopment_mono'
        mkdir -p $out/Data
        cp "$variation/LinuxPlayer" $out/
        cp -r "$variation/Data/Mono" "$variation/Data/MonoBleedingEdge" "$variation/Data/Resources" $out/Data/
      '';

  # WWise isn't available for Linux, so we stub it, therefore there is no audio in Odyssey, but at least its playable.
  wwise =
    pkgs.runCommand "alto-wwise-stub"
      {
        nativeBuildInputs = [
          pkgs.llvmPackages.llvm
          pkgs.lld
        ];
      }
      ''
        functions() {
          while read -r name; do
            printf '.globl %s\n.type %s,@function\n%s:\n' "$name" "$name" "$name"
          done
        }
        {
          echo .text
          grep -v -E '^CSharp_new_|_get$' ${./wwise-symbols.txt} | functions
          printf 'xor %%eax, %%eax\nxorps %%xmm0, %%xmm0\nret\n'
          grep -E '^CSharp_new_|_get$' ${./wwise-symbols.txt} | functions
          printf 'lea scratch(%%rip), %%rax\nxorps %%xmm0, %%xmm0\nret\n'
          printf '.bss\n.balign 64\nscratch: .zero 1048576\n'
          printf '.section .note.GNU-stack,"",@progbits\n'
        } > stub.s
        llvm-mc -triple=x86_64-unknown-linux-gnu -filetype=obj -o stub.o stub.s
        mkdir $out
        ld.lld -shared -z noexecstack -o $out/libAkSoundEngine.so stub.o
      '';

  # Patches the games' code to start without a Steam client or Apple's frameworks
  patcher =
    let
      mono = pkgs.buildPackages.mono;
    in
    pkgs.runCommand "alto-patcher" { } ''
      cecil=$(echo ${mono}/lib/mono/gac/Mono.Cecil/0.11.*/Mono.Cecil.dll)
      mkdir $out
      ${mono}/bin/mcs -r:"$cecil" -out:$out/patch.exe ${./patch.cs}
      cp "$cecil" $out/
    '';
in
{
  games.alto-collection = {
    desktopName = "The Alto Collection";
    comment = "Alto's Adventure and Alto's Odyssey";
    icon = steamIcon {
      app = 2837600;
      hash = "945a60abe33279b87e1552b0401e920751c41b51";
      sha256 = "sha256-OVqmEgA/OKp5pifdAxOZnX3BIYr5Rg/fMc4SetGCuXI=";
      size = 48;
    };
    depot = {
      app = 2837600;
      depot = 2837602;
      os = "macos";
    };
    runtimeInputs = with pkgs; [
      mono
      gamescope
      diffutils
      util-linux
    ];
    launch = ''
      data="$GAME_DIR/The Alto Collection.app/Contents/Resources/Data"
      if [ ! -d "$data" ]; then
        notify-send -a "The Alto Collection" -u critical "The Alto Collection isn't installed" \
          "Run alto-collection in a terminal to log in to Steam and download it"
        exit 1
      fi

      # The Linux player wants its data next to it, as "<name>_Data". Put that together from the Mac data, the
      # player's own Mono and resources, the Wwise stand-in and the patched code, redone whenever an update replaces
      # the code
      run="''${XDG_CACHE_HOME:-$HOME/.cache}/alto-collection"
      game="$run/The Alto Collection_Data"
      mkdir -p "$run"
      if [ ! "$run/Assembly-CSharp.dll" -nt "$data/Managed/Assembly-CSharp.dll" ]; then
        mono ${patcher}/patch.exe "$data/Managed/Assembly-CSharp.dll" "$run/Assembly-CSharp.dll.new"
        mv "$run/Assembly-CSharp.dll.new" "$run/Assembly-CSharp.dll"
      fi
      rm -rf "$game"
      mkdir -p "$game/Managed" "$game/Resources" "$game/Plugins/x86_64"
      for entry in "$data"/*; do
        case "''${entry##*/}" in
          Managed | Resources) ;;
          *) ln -s "$entry" "$game/" ;;
        esac
      done
      ln -s "$data/Managed/"* -t "$game/Managed/"
      ln -sf "$run/Assembly-CSharp.dll" "$game/Managed/"
      ln -s "$data/Resources/"* -t "$game/Resources/"
      ln -s "${player}/Data/Resources/unity default resources" "$game/Resources/"
      ln -s ${player}/Data/Mono ${player}/Data/MonoBleedingEdge "$game/"
      ln -s ${wwise}/libAkSoundEngine.so "$game/Plugins/x86_64/"
      # Copied rather than linked: it finds its data from its own path
      cmp -s ${player}/LinuxPlayer "$run/The Alto Collection.x86_64" ||
        install -m 755 ${player}/LinuxPlayer "$run/The Alto Collection.x86_64"

      # Without Steam the profile id is 0, and Alto's Adventure saves under a directory of it without making one
      mkdir -p "''${XDG_CONFIG_HOME:-$HOME/.config}/unity3d/Team Alto/The Alto Collection/0"

      # Landscape games: turn the screen while they run. Touch as a mouse, for its taps and holds
      niri msg output DSI-1 transform 90
      trap 'niri msg output DSI-1 transform normal' EXIT
      cd "$run"
      # The x86 Vulkan loader looks for drivers in XDG_DATA_DIRS, which on NixOS doesn't have the rootfs' /usr/share,
      # so name its x86 Turnip. Only for the game: gamescope is aarch64 and can't load it
      # On the big cores (4-7): FEX translating code it hasn't seen yet is what makes it hitch, and takes far longer on
      # the little ones
      gamescope -f --default-touch-mode 1 -W 2340 -H 1080 -w 2340 -h 1080 -- env -u WAYLAND_DISPLAY \
        VK_DRIVER_FILES=/usr/share/vulkan/icd.d/freedreno_icd.x86_64.json taskset -c 4-7 "./The Alto Collection.x86_64" "$@"
    '';
  };
}
