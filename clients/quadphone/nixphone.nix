{
  inputs,
  pkgs,
  lib,
  ...
}:
{
  imports = [ inputs.nixphone.nixosModules.sdm845-oneplus-fajita ];

  boot.kernelPackages = lib.mkForce (
    pkgs.linuxPackagesFor (
      pkgs.callPackage "${inputs.nixphone}/devices/common/sdm845-mainline/kernel" {
        argsOverride = rec {
          src = inputs.linux-quad;
          version = "7.4.0-rc4";
          modDirVersion = version;
        };
      }
    )
  );
}
