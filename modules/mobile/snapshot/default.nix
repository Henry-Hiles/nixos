{ pkgs, ... }:
{

  environment = {
    gnome.excludePackages = [ pkgs.snapshot ];
    systemPackages = [
      (pkgs.snapshot.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ./order-cameras-by-priority.patch
          ./rotate-photos-upright.patch
          ./use-whole-field-of-view.patch
          ./rotate-by-device-orientation.patch
          ./hardware-recording.patch
        ];
      }))
    ];
  };

  # Software encoding manages ~10 fps at the camera's full size
  users.users.quadradical.maid.gsettings.settings.org.gnome.Snapshot.enable-hardware-encoding = true;
}
