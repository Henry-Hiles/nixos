{ config, ... }:
{
  users = {
    mutableUsers = false;
    users =
      let
        password = config.age.secrets."password.age".path;
      in
      {
        root.hashedPasswordFile = password;
        quadradical = {
          isNormalUser = true;
          hashedPasswordFile = password;
          description = "QuadRadical";
          extraGroups = [
            "wheel"
            "networkmanager"
          ];
        };
      };
  };
}
