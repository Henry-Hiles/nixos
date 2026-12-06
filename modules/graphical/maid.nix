{
  config,
  inputs,
  lib,
  ...
}:
let
  gsettings = config.users.users.quadradical.maid.gsettings;
in
{
  imports = [ inputs.nix-maid.nixosModules.default ];

  systemd.user.services.maid-activation.before = lib.mkForce [ ];

  # NixOS keeps each app's schemas in its own share/gsettings-schemas/<name>, which gsettings only
  # finds through XDG_DATA_DIRS. Without them, settings for apps like Ptyxis and Clocks failed.
  users.users.quadradical.maid.systemd.services.maid-gsettings.script = lib.mkForce ''
    for dir in /run/current-system/sw/share/gsettings-schemas/*; do
      XDG_DATA_DIRS="$dir''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
    done
    export XDG_DATA_DIRS
    exec ${lib.getExe gsettings.package} ${gsettings.manifest}
  '';
}
