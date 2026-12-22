{
  config,
  lib,
  pkgs,
  ...
}: {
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

  # Run something on the dGPU: `nvidia-offload <cmd>`. Same as the nixpkgs script, plus the EGL
  # vendor, because battery sessions default to Mesa only (see uwsm/env-hyprland in home.nix).
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "nvidia-offload" ''
      export __NV_PRIME_RENDER_OFFLOAD=1
      export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
      export __GLX_VENDOR_LIBRARY_NAME=nvidia
      export __VK_LAYER_NV_optimus=NVIDIA_only
      export __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/10_nvidia.json
      exec "$@"
    '')
  ];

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
        amdgpuBusId = "PCI:101:0:0"; # lspci shows 65:00.0 in hex; this option is decimal
        # Replaced by the nvidia-offload below.
        offload.enableOffloadCmd = lib.mkForce false;
      };
    };
  };
}
