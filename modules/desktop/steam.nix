{ pkgs, ... }:
{
  programs = {
    steam = {
      enable = true;
      extraCompatPackages = [ pkgs.proton-ge-bin ];
    };
    steam-gamescope.enable = true;
  };

}
