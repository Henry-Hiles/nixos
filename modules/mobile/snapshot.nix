{ pkgs, ... }:
let
  mr =
    number: hash:
    pkgs.fetchpatch {
      name = "snapshot-mr-${toString number}.patch";
      url = "https://gitlab.gnome.org/GNOME/snapshot/-/merge_requests/${toString number}.patch";
      inherit hash;
    };
in
{
  environment = {
    gnome.excludePackages = [ pkgs.snapshot ];
    systemPackages = [
      (pkgs.snapshot.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          # Order cameras by their session priority
          (mr 474 "sha256-7HDLztSXA3KeSKo7R8Da2RmjGHe+BcWP3wAnrrip9M8=")
          # Use the camera's whole field of view. No MR yet, so from the fork's commit
          (pkgs.fetchpatch {
            name = "snapshot-use-whole-field-of-view.patch";
            url = "https://gitlab.gnome.org/Henry-Hiles/snapshot/-/commit/774ec68.patch";
            hash = "sha256-VWdKorIAkIJMlluUw7/+7I3/VDkqooko1ANczdbRYYk=";
          })
          # Rotate captures to match the device orientation
          (mr 475 "sha256-lz+p/y0Wk21x5CKKXb4ohALTpn8Pu/3v4yEqBvUPDlU=")
          # V4L2 hardware recording, and a bitrate that scales with the frame size
          (mr 473 "sha256-mQ3sedSvVSNmOzNj/G44At+rufLnNZ1gV92ausFl0gU=")
        ];
      }))
    ];
  };

  # Software encoding manages ~10 fps at the camera's full size
  users.users.quadradical.maid.gsettings.settings.org.gnome.Snapshot.enable-hardware-encoding = true;
}
