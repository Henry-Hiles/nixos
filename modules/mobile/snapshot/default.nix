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
          ./scale-recordings-down.patch
        ];
      }))
    ];
  };
}
