{ config, pkgs, ... }:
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
      # Incoming and ongoing calls as call.incoming/call.ongoing portal notifications, with
      # accept/decline/hang-up button purposes, for quadshell's call screen. Also drops Calls' own
      # ringer, as quadshell rings for them
      patches = (old.patches or [ ]) ++ [ ./calls-portal-call-notifications.patch ];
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

  networking.modemmanager = {
    enable = true;
    # Drop once nixpkgs has a release with them
    package = pkgs.modemmanager.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        (pkgs.fetchpatch {
          name = "mm-fix-cleanup-of-multiplexed-bearers.patch";
          url = "https://github.com/linux-mobile-broadband/ModemManager/commit/0edcb916ad2b7267caf73bbd9a31e46da0727a00.patch";
          hash = "sha256-77CkwOWXsiB+1VVID6c0/CSel9IA9UDHarJzhfMygJI=";
        })
        (pkgs.fetchpatch {
          name = "mm-netlink-fix-use-after-free.patch";
          url = "https://github.com/linux-mobile-broadband/ModemManager/commit/9317cbc4702c7d6283e42a498cd9812e19eeccf3.patch";
          hash = "sha256-xAFZX9LjkKpqDnIxssMkUSKzA02rlufwzNIgHrkt2Aw=";
        })
      ];
    });
  };

  # A sensor claimed while iio-sensor-proxy was still opening it (quadshell's
  # monitor-sensor, at boot) was never started, so auto-rotate got no readings.
  # Drop once https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/415
  # is in a release
  hardware.sensor.iio.package = pkgs.iio-sensor-proxy.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (pkgs.fetchpatch {
        name = "iio-sensor-proxy-setup-sensors-before-dbus.patch";
        url = "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/commit/a0d7a3568140ec418c89de2ea01090d114b8edd6.patch";
        hash = "sha256-nce81Y7M7xb9l82DcxbKn3HOpRciup6LBWR/j/Q4EBU=";
      })
    ];
  });

  systemd = {
    # Wake from suspend for calls and texts
    services.ModemManager.serviceConfig.ExecStart = [
      ""
      "${config.networking.modemmanager.package}/sbin/ModemManager --test-quick-suspend-resume"
    ];

    # Call audio goes straight from the codec to the DSP, so PipeWire's mute does
    # nothing, and the mic's only hardware "mute" (ADC4 at 0) just drops the
    # analog gain. Mirror the Voice Call mic's mute onto DEC7 at -84 dB instead.
    user.services.call-mic-mute = {
      description = "Mute the call mic in hardware when its PipeWire source is muted";
      wantedBy = [ "pipewire.service" ];
      after = [
        "pipewire.service"
        "wireplumber.service"
      ];
      partOf = [ "pipewire.service" ];
      path = [
        config.services.pipewire.package
        pkgs.jq
        pkgs.alsa-utils
      ];
      script = ''
        # holds DEC7's level from before muting, so a restart can still restore it
        saved="$XDG_RUNTIME_DIR/call-mic-mute"

        set_muted() {
          if [ "$1" = true ] && [ ! -e "$saved" ]; then
            amixer -c0 cget name='DEC7 Volume' | sed -n 's/^  : values=//p' > "$saved"
            amixer -c0 -q cset name='DEC7 Volume' 0
          elif [ "$1" = false ] && [ -e "$saved" ]; then
            amixer -c0 -q cset name='DEC7 Volume' "$(cat "$saved")"
            rm "$saved"
          fi
        }

        set_muted false

        # The call mic's mute lives in the card's input route; the node's own
        # Props don't follow it
        pw-dump -m \
          | jq --unbuffered -r '.[]
              | select(.info.props."device.name"? == "alsa_card.platform-sound")
              | .info.params
              | select(.Profile != null and .Route != null)
              | (.Profile[0].name | startswith("Voice Call"))
                and any(.Route[]; .direction == "Input" and .props.mute)' \
          | while read -r muted; do set_muted "$muted"; done
      '';
      serviceConfig = {
        Restart = "always";
        RestartSec = 2;
      };
    };
  };

  services = {
    # Let the modem's QRTR channel wake the system, for calls and texts
    udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="rpmsg", KERNEL=="4080000.remoteproc:glink-edge.IPCRTR.*", ATTR{power/wakeup}="enabled"
    '';

    # Modem audio goes modem -> DSP -> codec, but the codec's SLIMbus link only
    # powers up while its PCM is running, so keep the call nodes running even
    # with no stream linked. Should be fixed by the q6voice rework that Nura
    # has hired Linaro to do.
    pipewire.wireplumber.extraConfig."52-voice-call-keepalive"."monitor.alsa.rules" = [
      {
        matches = [ { "node.name" = "~alsa_(input|output)\\.platform-sound\\.Voice_Call__.*"; } ];
        actions.update-props = {
          "session.suspend-timeout-seconds" = 0;
          "node.pause-on-idle" = false;
          "node.always-process" = true;
        };
      }
    ];
  };

  hardware.bluetooth.settings.General.Experimental = true;

  users.users.geoclue.extraGroups = [ "networkmanager" ];
  location.provider = "geoclue2";
}
