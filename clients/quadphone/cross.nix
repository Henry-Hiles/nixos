{ inputs, ... }:
{
  imports = [ inputs.crossfill.nixosModules.default ];

  crossfill.enable = true;

  nixpkgs.buildPlatform = "x86_64-linux";
}
