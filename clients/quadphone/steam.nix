{ inputs, lib, ... }:
{
  imports = [ inputs.steam-arm64-nix.nixosModules.default ];

  nixpkgs.overlays = [
    inputs.steam-arm64-nix.overlays.default
    # guest-locales.nix runs glibc's localedef and locale at build time, which
    # the x86 builder can't execute for aarch64. Give it the build platform's
    # glibc instead: the locale files are the same (both 64-bit little-endian,
    # same glibc), and LOCPATH points at its output, not at glibc's path.
    (final: prev: {
      steam-arm64-fhs = prev.steam-arm64-fhs.override {
        callPackage =
          fn: args:
          final.callPackage fn (
            lib.optionalAttrs (baseNameOf fn == "guest-locales.nix") {
              inherit (final.buildPackages) glibc glibcLocales;
            }
            // args
          );
      };
      # the launcher untars Steam's icons at build time with ${gnutar}/bin/tar,
      # which cross-compiled is the aarch64 tar the x86 builder can't run
      steam-arm64 = prev.steam-arm64.override { inherit (final.buildPackages) gnutar; };
    })
  ];

  programs.steam-arm64 = {
    enable = true;
    pageSize = 4096;
    # x86 Linux games (Mini Metro) run through the host's FEX on a 4K kernel
    hostBinfmt = true;
  };
}
