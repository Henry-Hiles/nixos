{ pkgs, ... }:
{
  services.adw-bluetooth.enable = true;
  environment.systemPackages = with pkgs; [
    nmgui
    inkscape
    libreoffice
    prismlauncher
  ];
}
