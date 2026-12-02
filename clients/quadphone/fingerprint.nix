{ lib, ... }:
{
  # WIP: in-display Goodix fingerprint sensor, driven by its trusted app
  # (gfp9508) in QSEE. Follows https://github.com/wrobelda/goodix-fp-spi-linux
  boot.kernelPatches = [
    {
      # QSEECOM trusted apps through the TEE subsystem: app loading and
      # listener services. wrobelda/linux qcom-qseecom-tee @ 4855f9e2f0a1,
      # diffed against v7.1
      name = "tee-qseecom";
      patch = ./fingerprint/qseecom-tee.patch;
      structuredExtraConfig = with lib.kernel; {
        TEE_QSEECOM = module;
      };
    }
    {
      # Sensor power, reset and finger interrupt; the TA owns the SPI bus.
      # wrobelda/linux goodix-fp-spi @ 83178d7245d1, diffed against v7.1
      name = "goodix-fp-spi";
      patch = ./fingerprint/goodix-fp-spi.patch;
      structuredExtraConfig = with lib.kernel; {
        INPUT_GOODIX_FP_SPI = module;
      };
    }
    {
      # FOD high-brightness mode for the optical sensor: a write-only
      # "fod_hbm" sysfs attr on the DSI panel. The capture exposure is
      # calibrated for bright (green) illumination, so the FOD overlay
      # enables HBM transiently around the sensor read. The 6T ships two
      # panel variants; patch both so whichever binds has the control.
      name = "sofef00-fod-hbm";
      patch = ./fingerprint/sofef00-hbm.patch;
    }
    {
      name = "s6e3fc2x01-fod-hbm";
      patch = ./fingerprint/s6e3fc2x01-hbm.patch;
    }
  ];

  # The trusted app (gfp9508.mdt, .b00-.b07, from the stock modem partition's
  # image/ directory) is proprietary, so it's copied to the phone by hand
  # rather than packaged
  boot.kernelParams = [ "firmware_class.path=/var/lib/firmware" ];
  systemd.tmpfiles.settings.qsee-firmware."/var/lib/firmware".d.mode = "0755";

  # Downstream fajita.dtsi: 3.2 V from L22, reset GPIO 35, finger IRQ GPIO 121,
  # and GPIO 80 driven high to enable the sensor. The driver only matches the
  # reference part, which needs the same power, reset and interrupt handling.
  # L22 only feeds this sensor on fajita
  hardware.deviceTree.overlays = [
    {
      name = "fajita-goodix-fp";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        / {
          compatible = "oneplus,fajita";
        };

        &vreg_l22a_3p3 {
          regulator-min-microvolt = <3200000>;
          regulator-max-microvolt = <3200000>;
        };

        &tlmm {
          fp_enable_default: fp-enable-default-state {
            pins = "gpio80";
            function = "gpio";
            drive-strength = <8>;
            bias-pull-up;
            output-high;
          };

          fp_int_default: fp-int-default-state {
            pins = "gpio121";
            function = "gpio";
            drive-strength = <2>;
            bias-disable;
            input-enable;
          };
        };

        &{/} {
          fingerprint {
            compatible = "goodix,gf3626";

            interrupt-parent = <&tlmm>;
            interrupts = <121 1>; /* IRQ_TYPE_EDGE_RISING */

            reset-gpios = <&tlmm 35 1>; /* GPIO_ACTIVE_LOW */
            vdd-supply = <&vreg_l22a_3p3>;

            firmware-name = "gfp9508";

            pinctrl-names = "default";
            pinctrl-0 = <&fp_enable_default &fp_int_default>;
          };
        };
      '';
    }
  ];
}
