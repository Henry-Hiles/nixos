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
        # Software encoding manages ~10 fps at the camera's full size. Set as the
        # default, since maid can't see Snapshot's schema to set it
        postPatch = (old.postPatch or "") + ''
          sed -i '/"enable-hardware-encoding"/,/<\/key>/s|<default>false<|<default>true<|' \
            data/org.gnome.Snapshot.gschema.xml.in
          grep -A1 '"enable-hardware-encoding"' data/org.gnome.Snapshot.gschema.xml.in \
            | grep -q '<default>true<'
        '';
      }))
    ];
  };
}
