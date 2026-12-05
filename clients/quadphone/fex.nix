{ pkgs, utils, ... }:
let
  rootfs = "/run/fex-emu/rootfs";
  # Opened at registration (openBinary), so x86 binaries still run inside containers like pressure-vessel's
  registration = magic: {
    inherit (magic) magicOrExtension mask;
    interpreter = "${pkgs.fex}/bin/FEX";
    preserveArgvZero = true;
    openBinary = true;
    matchCredentials = true;
    fixBinary = true;
    wrapInterpreterInShell = false;
  };
in
{
  # Runs x86 games' Linux builds (see games.*) through FEX. The kernel has 4K pages, so straight on the host
  boot.binfmt.registrations = {
    FEX-x86_64 = registration utils.binfmtMagics.x86_64-linux;
    FEX-i386 = registration utils.binfmtMagics.i386-linux;
  };

  # x86 userspace for them, FEX's own Fedora image
  fileSystems.${rootfs} = {
    device = "${pkgs.fetchurl {
      # steam-arm64-nix's name for it, so the 1.4 GB already in the phone's store is reused
      name = "steam-x86-fedora-rootfs.ero";
      url = "https://rootfs.fex-emu.gg/Fedora_44/2026-08-11/Fedora_44.ero";
      hash = "sha256-2yUDxP8kouDTmrFp0FoTqRICsm0uhzI0AMxRtGpuHFg=";
    }}";
    fsType = "erofs";
    options = [
      "loop"
      "ro"
      "nosuid"
      "nodev"
      "nofail"
    ];
  };
  environment.sessionVariables.FEX_ROOTFS = rootfs;
}
