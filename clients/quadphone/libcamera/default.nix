{ lib, pkgs, ... }:
let
  # Software ISP autofocus: Milan Zamazal's "Autofocus basics for software ISP"
  # v3 (patchwork series 6375) rebased onto 0.8.0, plus focus statistics and
  # scaling the search to the lens range
  patched = pkgs.libcamera.overrideAttrs (old: {
    patches =
      (old.patches or [ ])
      ++ map (name: ./${name}) (
        lib.sort lib.lessThan (
          lib.filter (lib.hasSuffix ".patch") (builtins.attrNames (builtins.readDir ./.))
        )
      );

    postInstall = (old.postInstall or "") + ''
      for sensor in imx519 imx376; do
        install -Dm644 ${./af.yaml} $out/share/libcamera/ipa/softisp/$sensor.yaml
      done
    '';
  });
in
{
  # Swapped into the closure instead of overlaid, so PipeWire and everything else
  # linking libcamera stays cached. The patches don't touch the public ABI.
  # symlinkJoin keeps the name the same length as the native package's, which
  # replaceDependencies needs, the cross build's name has the target in it.
  system.replaceDependencies.replacements = [
    {
      oldDependency = pkgs.libcamera;
      newDependency = pkgs.symlinkJoin {
        inherit (pkgs.libcamera) name;
        paths = [ patched ];
      };
    }
  ];
}
