{ inputs, pkgs, ... }:
{
  imports = [ inputs.nixphone.nixosModules.sdm845-oneplus-fajita ];

  boot.kernelPatches = [
    {
      # Display off with IPA initialised hangs the next APPS power collapse
      # once MM1 has no sleep vote
      name = "sdm845-mm1-keepalive-sleep";
      patch = ./0001-interconnect-qcom-sdm845-Keep-MM1-voted-in-the-sleep.patch;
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
      # crashing at boot. Also publishes/clears cb+rpdev under recv_lock so rx
      # can't see cb without rpdev. Drop once the tree has v2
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
    {
      # The rear cameras' LC898217XC focus motors were only in comments, so
      # no lens subdevice existed and focus couldn't be driven
      name = "sdm845-oneplus-camera-lens-actuators";
      patch = ./0007-arm64-dts-qcom-sdm845-oneplus-Describe-the-rear-camera-lens-actuators.patch;
    }
    {
      # The CCI pull-ups are on the sensors' VIO, so opening a lens with no
      # sensor powered times out and leaves the CCI master stuck
      name = "sdm845-oneplus-camera-vio-always-on";
      patch = ./0008-arm64-dts-qcom-sdm845-oneplus-Keep-the-camera-I-O-supply-on.patch;
    }
    {
      # The camera hardware loses its state over suspend, so a running stream
      # froze until the app restarted it
      name = "camss-restart-streaming-after-sleep";
      patch = ./0009-media-qcom-camss-Restart-streaming-after-system-slee.patch;
    }
    {
      # Venus signalled the end of a stream with a made-up buffer address,
      # which crashes the SDM845 firmware past recovery. The decoder fix is
      # David Heidelberg's, on sdm845-linus. Drop once the tree has it
      name = "venus-vdec-real-eos-buffer";
      patch = pkgs.fetchpatch {
        name = "venus-vdec-real-eos-buffer.patch";
        url = "https://codeberg.org/sdm845/linux/commit/dc040bb5b3980e1d1926ebb5284d960ddd3d83ab.patch";
        hash = "sha256-6ONsRjvKF0MUYoFxsTU/LM/pQw/wD2IEUkm+VHVc/+A=";
      };
    }
    {
      # The same for the encoder, so stopping a recording doesn't take the
      # video core down until reboot
      name = "venus-venc-real-eos-buffer";
      patch = ./0011-media-venus-venc-signal-EOS-with-a-real-buffer.patch;
    }
    {
      # Bitstream buffers were smaller than the firmware accepts unless the
      # height was a multiple of 16, so 1080p or the camera's 1748 lines
      # never encoded
      name = "venc-firmware-bitstream-buffer-size";
      patch = ./0012-media-venus-venc-size-bitstream-buffers-to-the-firmware.patch;
    }
    {
      # Rate control went by timestamps, which GStreamer sets to the frame
      # number in seconds, so recordings came out at ~30x the bitrate
      name = "venc-rate-control-by-frame-rate";
      patch = ./0013-media-venus-venc-rate-control-by-the-frame-rate-not-.patch;
    }
    {
      # The battery charge current was fixed at 1A, ignoring the 1.8A the
      # battery node allows
      name = "qcom-smbx-battery-charge-current";
      patch = ./0014-power-supply-qcom_smbx-Use-the-battery-s-charge-curr.patch;
    }
    {
      # The input current only followed APSD (1.5A at most), not the 3A a
      # Type-C or PD charger offers
      name = "qcom-smbx-typec-current-limit";
      patch = ./0015-power-supply-qcom_smbx-Use-the-Type-C-port-s-current.patch;
    }
    {
      name = "pmi8998-charger-binding-power-supplies";
      patch = ./0016-dt-bindings-power-supply-qcom-pmi8998-charger-Allow-.patch;
    }
    {
      name = "sdm845-oneplus-charger-supplied-by-typec";
      patch = ./0017-arm64-dts-qcom-sdm845-oneplus-Supply-the-charger-fro.patch;
    }
  ];
}
