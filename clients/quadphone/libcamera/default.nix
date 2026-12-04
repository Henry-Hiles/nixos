{ lib, pkgs, ... }:
let
  series =
    id: hash:
    pkgs.fetchpatch {
      name = "libcamera-${toString id}.patch";
      url = "https://patchwork.libcamera.org/patch/${toString id}/mbox/";
      inherit hash;
    };

  # Master rather than 0.8.0 for the AGC frame duration rework, which lets
  # exposure go past the default frame length in the dark (down to 15fps).
  # Its public ABI is 0.8.0's (only SizeRange's inline constructors became
  # constexpr, and ColourTemperature inout), so replaceDependencies is fine.
  # Patches are Milan Zamazal's "Autofocus basics for software ISP" v3
  # (patchwork series 6375), then the branches in my libcamera fork:
  # autofocus statistics and fixes, sensor helpers, Adjust defaults from the
  # tuning file and a chroma denoise in the GPU debayer
  patched = pkgs.libcamera.overrideAttrs (old: {
    src = pkgs.fetchFromGitLab {
      domain = "gitlab.freedesktop.org";
      owner = "camera";
      repo = "libcamera";
      rev = "3c8337a0e6d358e6cb21eb6fc22099c93c056208";
      hash = "sha256-pRQHVefQ0YiI+xZaYCSdr+oh8St1N0Mb7iEbfzAAQyY=";
    };

    patches =
      (old.patches or [ ])
      ++ [
        (series 29049 "sha256-v/aEN3SgLQIXgTZ8BAVXIaF7bJfXd7ZbKpg+p75jAHY=")
        (series 29050 "sha256-VHx9TXYYCj8AvjImhgCYa0IskCMwJClXRb3r2wlzhDQ=")
        (series 29051 "sha256-V6Ay34kRrYgYo/q3YTUttPOUn2yV031jj7P8OgmIZlU=")
        (series 29052 "sha256-ygl4bcdg7/69YZqjGhG0LQiuN6PpooKQGm5BT9AJNn8=")
        (series 29053 "sha256-c911ApKk4GHwXktIFaMBxgc3QL+t3DL2+po+DKvXhJw=")
        (series 29054 "sha256-PDZbbd2SgboPDiYgfQwB54Q2a7gn/NHN8hO0a3A5/Hg=")
        (series 29055 "sha256-4AN2VDfPJrA1Weqyy/bqI9UEwNPJyjULahfmqp1f7tE=")
        (series 29056 "sha256-owwr74BgRNx+LJD4XnsWOoU9L4QuIPl8nIIhdEbID84=")
      ]
      ++ map (name: ./${name}) (
        lib.sort lib.lessThan (
          lib.filter (lib.hasSuffix ".patch") (builtins.attrNames (builtins.readDir ./.))
        )
      );

    postInstall = (old.postInstall or "") + ''
      install -Dm644 ${./imx519.yaml} $out/share/libcamera/ipa/softisp/imx519.yaml
      install -Dm644 ${./af.yaml} $out/share/libcamera/ipa/softisp/imx376.yaml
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

  services.pipewire.wireplumber.extraConfig."53-camera-names"."monitor.libcamera.rules" =
    lib.mapAttrsToList
      (camera: props: {
        matches = [ { "node.name" = "libcamera_input._base_soc_0_cci_ac4a000_${camera}"; } ];
        actions.update-props = props;
      })
      {
        "i2c-bus_0_camera_1a" = {
          "node.description" = "Primary Back Camera";
          "priority.session" = 850;
        };
        "i2c-bus_1_camera_10"."node.description" = "Secondary Back Camera";
        "i2c-bus_0_camera_10"."node.description" = "Front Camera";
      };
}
