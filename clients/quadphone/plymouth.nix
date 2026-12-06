{
  boot = {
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
