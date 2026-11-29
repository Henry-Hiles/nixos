{ pkgs, ... }:
{
  # programs.calls without its callaudiod D-Bus service: Calls uses libcall-ui's
  # WirePlumber audio handler instead
  programs = {
    feedbackd.enable = true;
    dconf.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # Mute/speaker through WirePlumber instead of the deprecated callaudiod,
    # which also switches the card's profile alongside WirePlumber's
    # ModemManager plugin. Drop once
    # https://gitlab.gnome.org/World/Phosh/libcall-ui/-/merge_requests/104
    # is merged and Calls uses it
    (calls.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        rm -r subprojects/libcall-ui
        cp -r --no-preserve=mode ${
          fetchFromGitLab {
            domain = "gitlab.gnome.org";
            owner = "bharadwaj-raju";
            repo = "libcall-ui";
            rev = "91ce0d607820db14fd5673f11c609f444ada0998"; # wp-backend
            hash = "sha256-sU8+CDRoiuprjlK9/cqZRS7j/lBfjZQWxOtfl4M0xxo=";
          }
        } subprojects/libcall-ui

        substituteInPlace src/calls-application.c \
          --replace-fail '#include <call-ui.h>' $'#include <call-ui.h>\n#include <cui-audio-handler-wireplumber.h>' \
          --replace-fail 'cui_init (TRUE);' 'cui_init (FALSE); cui_set_default_audio_handler (CUI_AUDIO_HANDLER (cui_audio_handler_wireplumber_new ()));'
      '';
      buildInputs = old.buildInputs ++ [ wireplumber ];
      mesonFlags = old.mesonFlags ++ [ "-Dlibcall-ui:wireplumber=enabled" ];
    }))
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

  # Classic Bluetooth only: dual-mode headsets (e.g. Logitech G522) otherwise
  # pair over LE, which carries no audio profiles, so no sink appears
  hardware.bluetooth.settings.General.ControllerMode = "bredr";

  users.users.geoclue.extraGroups = [ "networkmanager" ];
  location.provider = "geoclue2";
}
