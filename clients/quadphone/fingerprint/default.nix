{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  goodix-fp-firmware = pkgs.writeShellApplication {
    name = "goodix-fp-firmware";
    runtimeInputs = with pkgs; [
      util-linux
      binutils-unwrapped # readelf
      gawk
    ];
    text = ''
      dir=/var/lib/goodix-fp
      mnt=$(mktemp -d)
      trap 'umount -q "$mnt" || true; rmdir "$mnt"' EXIT

      # gfp9508.mdt and its .bNN segments, in the modem partition's image/
      for slot in a b; do
        [ -e "$dir/firmware/gfp9508.mdt" ] && break
        mount -o ro,shortname=lower "/dev/disk/by-partlabel/modem_$slot" "$mnt" || continue
        if [ -e "$mnt/image/gfp9508.mdt" ]; then
          mkdir -p "$dir/firmware.new"
          cp "$mnt"/image/gfp9508.* "$dir/firmware.new"
          mv "$dir/firmware.new" "$dir/firmware"
        fi
        umount "$mnt"
      done

      # g_default_fake_params, from libgf_ud_hal.so's .data
      for slot in a b; do
        [ -e "$dir/fake_params.bin" ] && break
        mount -o ro,noload "/dev/disk/by-partlabel/vendor_$slot" "$mnt" || continue
        hal=$mnt/lib64/libgf_ud_hal.so
        if [ -e "$hal" ]; then
          read -r value size ndx < <(readelf -sW --dyn-syms "$hal" |
            awk '$8 == "g_default_fake_params" { print $2, $3, $7; exit }')
          read -r addr offset < <(readelf -SW "$hal" | sed 's/\[ */[/' |
            awk -v section="[$ndx]" '$1 == section { print $4, $5 }')
          dd if="$hal" of="$dir/fake_params.new" status=none iflag=skip_bytes,count_bytes \
            skip=$((0x$offset + 0x$value - 0x$addr)) count=$((size))
          mv "$dir/fake_params.new" "$dir/fake_params.bin"
        fi
        umount "$mnt"
      done

      [ -e "$dir/firmware/gfp9508.mdt" ] && [ -e "$dir/fake_params.bin" ]
    '';
  };

  # Our fork, with the goodixqsee driver
  libfprint = pkgs.libfprint.overrideAttrs (old: {
    src = inputs.libfprint-goodixqsee;
    # Its build runs what it's just built, for the udev rules and metainfo,
    # so cross builds need an emulator. The docs and introspection (only for
    # tests here) want more than that, and aren't needed
    nativeBuildInputs =
      old.nativeBuildInputs
      ++ lib.optional (
        !pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform
      ) pkgs.mesonEmulatorHook;
    outputs = [ "out" ];
    mesonFlags = old.mesonFlags ++ [
      "-Ddoc=false"
      "-Dintrospection=false"
    ];
  });
in
{
  # The in-display Goodix sensor, driven by its trusted app (gfp9508) in QSEE,
  # after https://github.com/wrobelda/goodix-fp-spi-linux. qseecom-supplicant
  # loads the TA and serves it, libfprint's goodixqsee driver talks to it, and
  # quadshell draws the green spot that lights the sensor and unlocks with it.
  # Enroll with fprintd-enroll
  boot.kernelPatches = [
    {
      # QSEECOM trusted apps through the TEE subsystem: app loading and
      # listener services. wrobelda/linux qcom-qseecom-tee's 45 commits on v7.1
      name = "tee-qseecom";
      patch = pkgs.fetchpatch {
        name = "tee-qseecom.patch";
        url = "https://github.com/wrobelda/linux/compare/8cd9520d35a6c38db6567e97dd93b1f11f185dc6...4855f9e2f0a1e44e32404c7c4ce56e5052fd04ce.diff";
        hash = "sha256-YpTNsuKKTLilAH+EtcpLgAK1z9fSDhMAayXheYf93Yo=";
      };
      structuredExtraConfig = with lib.kernel; {
        TEE_QSEECOM = module;
      };
    }
    {
      # An app call waiting on the supplicant lets the freezer through, so
      # suspending in the middle of one, as when the lock screen starts a
      # fingerprint check as the phone suspends, doesn't stall for 20 s
      name = "qseecom-tee-freezable-listener";
      patch = ./qseecom-tee-freezable-listener.patch;
    }
    {
      # Sensor power, reset and finger interrupt; the TA owns the SPI bus.
      # wrobelda/linux goodix-fp-spi's 4 commits on v7.1
      name = "goodix-fp-spi";
      patch = pkgs.fetchpatch {
        name = "goodix-fp-spi.patch";
        url = "https://github.com/wrobelda/linux/compare/8cd9520d35a6c38db6567e97dd93b1f11f185dc6...83178d7245d1a06e01f7202225037d5644f29041.diff";
        hash = "sha256-7IIrxqC8k0bKDSMUEl8lmB7RNhsN8zcCjCkG8avlQBQ=";
      };
      structuredExtraConfig = with lib.kernel; {
        INPUT_GOODIX_FP_SPI = module;
      };
    }
    {
      # Where the sensor sits, in touchscreen coordinates, from the device
      # tree as x-origin, y-origin, x-size and y-size, in sysfs as touch_area
      name = "goodix-fp-spi-touch-area";
      patch = ./goodix-fp-spi-touch-area.patch;
    }
    {
      # The touchscreen, as a wakeup source, keeps its power over suspend, so
      # a finger on the sensor can wake the phone to unlock it
      name = "rmi4-i2c-wake-power";
      patch = ./rmi4-i2c-wake-power.patch;
    }
    {
      # FOD high-brightness mode: a write-only "fod_hbm" sysfs attr on the
      # DSI panel. The driver doesn't use it, as green at the normal maximum
      # brightness reads fine indoors; it's here to try in bright light.
      # The 6T ships two panel variants, and this phone has the s6e3fc2x01
      name = "sofef00-fod-hbm";
      patch = ./sofef00-hbm.patch;
    }
    {
      name = "s6e3fc2x01-fod-hbm";
      patch = ./s6e3fc2x01-hbm.patch;
    }
  ];

  imports = [ inputs.qseecom-supplicant.nixosModules.default ];

  # Serves what QSEE trusted apps call back into. It doesn't load the
  # sensor's: libfprint loads it on open and unloads it on close, as the app
  # leaks memory on every init and wedges on about the eleventh
  services = {
    qseecom-supplicant = {
      enable = true;
      root = "/var/lib/goodix-fp";
    };
    fprintd = {
      enable = true;
      package = (pkgs.fprintd.override { inherit libfprint; }).overrideAttrs (old: {
        # gdbus-codegen, which cross builds don't otherwise get
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.buildPackages.glib ];
      });
    };
  };

  # The app and its anti-spoof model, where the kernel and libfprint look for
  # firmware. They're only on the phone, so extracted at runtime and linked to
  # here; compressing would break the links
  hardware.firmware = [
    (pkgs.runCommand "gfp9508-firmware" { passthru.compressFirmware = false; } ''
      mkdir -p $out/lib/firmware
      for f in mdt b00 b01 b02 b03 b04 b05 b06 b07; do
        ln -s /var/lib/goodix-fp/firmware/gfp9508.$f $out/lib/firmware/
      done
      ln -s /var/lib/goodix-fp/fake_params.bin $out/lib/firmware/gfp9508-fake-params.bin
    '')
  ];

  systemd.services = {
    qseecom-supplicant.serviceConfig.ExecStartPre = lib.getExe goodix-fp-firmware;
    fprintd = {
      wants = [ "qseecom-supplicant.service" ];
      after = [ "qseecom-supplicant.service" ];
      # The TEE, the sensor's power, and the touchscreen it waits for a finger on
      serviceConfig.DeviceAllow = [
        "char-tee rw"
        "/dev/goodix_fp rw"
        "char-input r"
      ];
    };
  };

  programs.quadshell.fingerprint = {
    enable = true;
    spot = {
      x = 531;
      y = 2053;
      radius = 100;
      panelWidth = 1080;
      panelHeight = 2340;
    };
  };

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

            /* Under the panel, and where on its touchscreen */
            panel = <&display_panel>;
            x-origin = <431>;
            y-origin = <1953>;
            x-size = <200>;
            y-size = <200>;

            pinctrl-names = "default";
            pinctrl-0 = <&fp_enable_default &fp_int_default>;
          };
        };

        /*
         * The touchscreen on the same panel, which tells a finger on the
         * sensor, and can wake the phone for one while suspended. The panel
         * goes on the device rather than its F12 node, which has no device
         * for the kernel to link to the panel
         */
        &{/soc@0/geniqup@ac0000/i2c@a90000/synaptics-rmi4-i2c@20} {
          panel = <&display_panel>;
          wakeup-source;
        };
      '';
    }
  ];
}
