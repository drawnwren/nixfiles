{config, ...}: {
  boot.extraModprobeConfig = ''
    options nvidia NVreg_UsePageAttributeTable=1
    options nvidia-drm modeset=1
    options nvidia-modeset hdmi_deepcolor=1
    # Keep Bluetooth controller responsive during long A2DP sessions.
    options btusb enable_autosuspend=n
  '';
  systemd.services.nvidia-control-devices = {
    wantedBy = ["multi-user.target"];
    serviceConfig.ExecStart = "${config.hardware.nvidia.package.bin}/bin/nvidia-smi";
  };

  hardware = {
    graphics = {
      enable = true;
      enable32Bit = true; # Required for Steam and 32-bit applications
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings = {
        General = {
          FastConnectable = false;
        };
      };
    };
    nvidia = {
      open = false;

      powerManagement = {
        enable = true;
        finegrained = false; # Changed from true - prevents D3cold sleep state causing HDMI issues
      };

      nvidiaSettings = true;

      # nvidia-powerd; supergfxd's udev rule starts/stops it on AC changes.
      dynamicBoost.enable = true;

      prime = {
        nvidiaBusId = "PCI:01:0:0";
        amdgpuBusId = "PCI:65:0:0";
      };
    };
  };
}
