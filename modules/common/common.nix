{
  security.rtkit.enable = true;
  nixpkgs.config.allowUnfree = true;
  i18n.defaultLocale = "en_CA.UTF-8";
  hardware.enableRedistributableFirmware = true;
}
