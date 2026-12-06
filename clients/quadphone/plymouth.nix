{
  boot = {
    plymouth.extraConfig = ''
      # Power button (XKB_KEY_XF86PowerOff) toggles the splash and the boot log, like Esc.
      XkbExtraEscButton=0x1008ff2a
    '';
    # Plymouth turns the splash off if any serial console is active, and ttyMSM0 is.
    kernelParams = [
      "plymouth.ignore-serial-consoles"
      # TODO: temporary, writes /var/log/plymouth-debug.log to check the power button toggle
      "plymouth.debug"
    ];

    initrd.systemd = {
      # Plymouth can't take a passphrase without a keyboard; leave the prompt to unl0kr.
      paths.systemd-ask-password-plymouth.unitConfig.ConditionPathExists = "!/etc/unl0kr.conf";
      services.systemd-ask-password-plymouth.unitConfig.ConditionPathExists = "!/etc/unl0kr.conf";

      # Upstream unl0kr refuses to run alongside Plymouth. Let it, and hand it the
      # display for the prompt: deactivate drops Plymouth's hold on DRM and input.
      paths.unl0kr-agent.unitConfig.ConditionPathExists = "";
      services.unl0kr-agent = {
        unitConfig.ConditionPathExists = "";
        serviceConfig = {
          ExecStartPre = "-/bin/plymouth deactivate";
          ExecStopPost = "-/bin/plymouth reactivate";
        };
      };
    };
  };
}
