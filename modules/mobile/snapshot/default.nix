{ pkgs, ... }:
{

  environment = {
    gnome.excludePackages = [ pkgs.snapshot ];
    systemPackages = [
      (pkgs.snapshot.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./order-cameras-by-priority.patch ];
      }))
    ];
  };
}
