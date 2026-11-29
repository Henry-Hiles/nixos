{ pkgs, ... }:
{
  programs = {
    feedbackd.enable = true;
    calls.enable = true;
  };

  environment.systemPackages = with pkgs; [
    chatty
  ];

  # chatty always links libcmatrix, which needs olm, even if Matrix isn't used
  nixpkgs.config.permittedInsecurePackages = [
    "olm-3.2.16"
  ];

  networking.modemmanager.enable = true;

  # Modem audio goes modem -> DSP -> codec, but the codec's SLIMbus link only
  # powers up while its PCM is running, so keep the call nodes running even
  # with no stream linked. Should be fixed by the q6voice rework that Nura
  # has hired Linaro to do.
  services.pipewire.wireplumber.extraConfig."52-voice-call-keepalive"."monitor.alsa.rules" = [
    {
      matches = [ { "node.name" = "~alsa_(input|output)\\.platform-sound\\.Voice_Call__.*"; } ];
      actions.update-props = {
        "session.suspend-timeout-seconds" = 0;
        "node.pause-on-idle" = false;
        "node.always-process" = true;
      };
    }
  ];

  nixpkgs.overlays = [
    (final: prev: {
      # 0.1.99 leaves call routing to WirePlumber's ModemManager plugin and only
      # handles mute/speaker, otherwise both switch the card's profile at once.
      # Should be removed once https://gitlab.gnome.org/World/Phosh/libcall-ui/-/merge_requests/104
      # is merged and gnome-calls starts to use it.
      callaudiod = prev.callaudiod.overrideAttrs (old: {
        version = "0.1.99";
        src = final.fetchFromGitLab {
          owner = "mobian1";
          repo = "callaudiod";
          tag = "0.1.99";
          hash = "sha256-uHE9rctUcFBA3+lpd56wkEjs25Ob0FBZGQ3wyczdFcI=";
        };
        buildInputs = old.buildInputs ++ [ final.appstream ];
        # pipewire-pulse calls itself "PulseAudio (on PipeWire x.y.z)"
        postPatch = ''
          substituteInPlace src/cad-pulse.c --replace-fail '"Pipewire"' '"PipeWire"'
        '';
        # It dlopens libwireplumber to check the version
        postFixup = ''
          patchelf --add-rpath ${final.lib.getLib final.wireplumber}/lib $out/bin/callaudiod
        '';
      });
    })
  ];

  # Classic Bluetooth only: dual-mode headsets (e.g. Logitech G522) otherwise
  # pair over LE, which carries no audio profiles, so no sink appears
  hardware.bluetooth.settings.General.ControllerMode = "bredr";

  users.users.geoclue.extraGroups = [ "networkmanager" ];
  location.provider = "geoclue2";
}
