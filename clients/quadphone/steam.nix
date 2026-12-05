{
  inputs,
  config,
  lib,
  ...
}:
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
        # buildFHSEnv points only its own (cross-built) glibc's ld.so.cache at the
        # FHS cache, but cross.nix substitutes bash etc. from the native cache, so
        # their loader finds no cache and Steam's LD_PRELOADed overlay can't load
        # libGL.so.1, killing every game launch's /bin/sh. Point the native glibc's too.
        buildFHSEnv =
          args:
          let
            native = inputs.nixpkgs.legacyPackages.${final.stdenv.hostPlatform.system}.glibc;
          in
          final.buildFHSEnv (
            args
            // lib.optionalAttrs (native.outPath != final.glibc.outPath) {
              extraBwrapArgs = (args.extraBwrapArgs or [ ]) ++ [
                "--tmpfs ${native}/etc"
                "--symlink /etc/ld.so.conf ${native}/etc/ld.so.conf"
                "--symlink /etc/ld.so.cache ${native}/etc/ld.so.cache"
                "--ro-bind ${native}/etc/rpc ${native}/etc/rpc"
                "--remount-ro ${native}/etc"
              ];
            }
          );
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
      # The flake patches gamescope for GPUs with no display node (Asahi). The
      # 6T's Adreno and DPU share one msm device, so drop it and keep the cached build.
      gamescope = prev.gamescope.overrideAttrs (o: {
        patches = lib.filter (p: baseNameOf p != "gamescope-render-only-nested.patch") o.patches;
      });
    })
  ];

  # Valve's FEX (FEX-2612) deadlocks forked children when its DiskCache thread
  # holds a lock at fork(), hanging pressure-vessel's shell scripts on launch
  environment.sessionVariables.FEX_DISKCACHE = "0";

  systemd.user.tmpfiles.rules = [
    "L %h/.steam/sdk64 - - - - %h/.local/share/Steam/linux64"
    "L %h/.steam/sdk32 - - - - %h/.local/share/Steam/linux32"
  ];

  programs = {
    steam-arm64 = {
      enable = true;
      pageSize = 4096;
      hostBinfmt = true;
      gamescopeSession = {
        enable = true;
        args = [
          "-f"
          "--default-touch-mode"
          "4"
          "-W"
          "1080"
          "-H"
          "2340"
          "-w"
          "1080"
          "-h"
          "2340"
        ];
      };
    };
    steam-gamescope =
      let
        cfg = config.programs.steam-arm64;
      in
      {
        enable = true;
        inherit (cfg) package;
        commands = [
          "steam"
          "steam-arm64"
        ];
        gamescopeArgs = cfg.gamescopeSession.args;
        inherit (cfg.gamescopeSession) steamArgs;
      };
  };
}
