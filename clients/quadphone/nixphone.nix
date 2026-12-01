{ inputs, ... }:
{
  imports = [ inputs.nixphone.nixosModules.sdm845-oneplus-fajita ];

  # TODO: Upstream to nixphone
  boot.initrd = {
    availableKernelModules = [
      "dispcc_sdm845"
      "gpucc_sdm845"
    ];
    # msm can bring the GPU up while still in the initrd, depending on timing
    extraFirmwarePaths = [
      "qcom/a630_sqe.fw.zst"
      "qcom/a630_gmu.bin.zst"
      "qcom/sdm845/OnePlus/enchilada/a630_zap.mbn.zst"
    ];

    # DEBUG: arm the hardware watchdog from the initrd on, so a hang resets
    # into crashdump (and can be ramdumped) instead of sitting there
    kernelModules = [ "qcom_wdt" ];
    systemd.settings.Manager.RuntimeWatchdogSec = "30s";
  };

  # DEBUG: turn stuck tasks and lockups into panics, which stop the watchdog
  # being fed, so silent boot hangs end up in crashdump too
  boot.kernelParams = [
    "hung_task_panic=1"
    "hung_task_timeout_secs=60"
    "softlockup_panic=1"
    "hardlockup_panic=1"
  ];
  systemd.settings.Manager.RuntimeWatchdogSec = "30s";
  services.journald.settings.Journal.SyncIntervalSec = "5s";

  boot.kernelPatches = [
    {
      # Display off with IPA initialised hangs the next APPS power collapse
      # once MM1 has no sleep vote
      name = "sdm845-mm1-keepalive-sleep";
      patch = ./0001-interconnect-qcom-sdm845-Keep-MM1-voted-in-the-sleep.patch;
    }
    {
      # DEBUG: USB PD against a PC port that doesn't speak PD keeps hard
      # resetting the port, dropping the USB link mid-enumeration. PD is off
      # by default; tcpm.pd_disable=0 (or echo N + rebind typec) turns it on
      name = "tcpm-pd-disable-param";
      patch = ./0005-usb-typec-tcpm-Add-pd_disable-module-parameter.patch;
    }
    {
      # PM8998 GPIO3 isn't writable from HLOS, so the unused SW_CTRL pinctrl
      # fails with -EPERM on every boot
      name = "sdm845-oneplus-wcn3990-drop-sw-ctrl-pinctrl";
      patch = ./0002-arm64-dts-qcom-sdm845-oneplus-Drop-the-WCN3990-SW_CTRL.patch;
    }
    {
      # The tree has v1 of the glink rx wakeup patch, which dereferences a NULL
      # ept.rpdev if data arrives while qrtr_smd is still opening the channel,
      # crashing at boot. Drop once the tree has v2
      name = "rpmsg-glink-wakeup-v2";
      patch = ./0006-rpmsg-glink-Only-report-rx-wakeups-for-delivered-mes.patch;
    }
    {
      # Only data for userspace (calls, texts) wakes the system from the
      # modem's QRTR channel, not ath10k's own QMI traffic while suspending
      name = "qrtr-smd-only-wake-for-userspace-data";
      patch = ./0003-net-qrtr-smd-Only-wake-for-data-to-userspace.patch;
    }
    {
      # Removing the WiFi key on every disconnect times out after 3s, as
      # ath10k only completes key installs on the HTT security indication
      name = "ath10k-complete-key-install-on-wmi-event";
      patch = ./0004-wifi-ath10k-Complete-key-installs-on-WMI-install-key.patch;
    }
  ];
}
