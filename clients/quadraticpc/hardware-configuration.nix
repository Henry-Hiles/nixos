{
  boot = {
    kernelModules = [ "kvm-amd" ];
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "ahci"
      "usb_storage"
      "usbhid"
      "sd_mod"
    ];
  };

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/7d01741d-d58f-49d4-b3a2-4d37d953873d";
      fsType = "ext4";
    };
    "/boot" = {
      device = "/dev/disk/by-uuid/E841-063C";
      fsType = "vfat";
    };
    "/mnt/secondary" = {
      device = "/dev/disk/by-uuid/02240e1d-541f-43d1-b902-42ef8d2b01f4";
      fsType = "ext4";
      options = [ "nofail" ];
    };
  };

  hardware = {
    amdgpu.initrd.enable = true;
    cpu.amd.updateMicrocode = true;
  };
}
