{ lib, pkgs, ... }:
let
  series =
    id: hash:
    pkgs.fetchpatch {
      name = "libcamera-${toString id}.patch";
      url = "https://patchwork.libcamera.org/patch/${toString id}/mbox/";
      inherit hash;
    };

  # Software ISP autofocus: Milan Zamazal's "Autofocus basics for software ISP"
  # v3 (patchwork series 6375), with 7/8 rebased onto 0.8.0, plus focus
  # statistics (centre of the frame), scaling the search to the lens range,
  # not drifting past the focus peak and not ending a scan on one noisy sample.
  # 0020-0021 list the sensor modes' own sizes, which keep the whole view
  patched = pkgs.libcamera.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (series 29049 "sha256-v/aEN3SgLQIXgTZ8BAVXIaF7bJfXd7ZbKpg+p75jAHY=")
      (series 29050 "sha256-VHx9TXYYCj8AvjImhgCYa0IskCMwJClXRb3r2wlzhDQ=")
      (series 29051 "sha256-V6Ay34kRrYgYo/q3YTUttPOUn2yV031jj7P8OgmIZlU=")
      (series 29052 "sha256-ygl4bcdg7/69YZqjGhG0LQiuN6PpooKQGm5BT9AJNn8=")
      (series 29053 "sha256-c911ApKk4GHwXktIFaMBxgc3QL+t3DL2+po+DKvXhJw=")
      (series 29054 "sha256-PDZbbd2SgboPDiYgfQwB54Q2a7gn/NHN8hO0a3A5/Hg=")
      ./0007-libcamera-software_isp-Add-autofocus-controls.patch
      (series 29056 "sha256-owwr74BgRNx+LJD4XnsWOoU9L4QuIPl8nIIhdEbID84=")
      ./0009-libcamera-software_isp-Compute-autofocus-sharpness.patch
      ./0010-ipa-libipa-af-Scale-the-focus-search-to-the-lens-ran.patch
      ./0011-ipa-libipa-af-Don-t-drift-past-the-focus-peak.patch
      ./0012-libcamera-software_isp-Measure-autofocus-sharpness-i.patch
      ./0013-ipa-libipa-af-Don-t-end-a-scan-on-a-single-drop.patch
      ./0014-ipa-libipa-camera_sensor_helper-Add-IMX371-IMX376-an.patch
      ./0015-libcamera-shaders-bayer_1x_packed-Add-a-chroma-denoi.patch
      ./0016-ipa-softisp-adjust-Read-the-defaults-from-the-tuning.patch
      ./0017-libcamera-software_isp-Use-a-noise-thresholded-gradi.patch
      ./0019-libcamera-software_isp-Make-autofocus-work-on-scenes.patch
      ./0020-libcamera-stream-Allow-discrete-sizes-next-to-a-rang.patch
      ./0021-pipeline-simple-List-the-largest-output-of-each-capt.patch
    ];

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
