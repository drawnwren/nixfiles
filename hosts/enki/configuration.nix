{
  pkgs,
  lib,
  inputs,
  ...
}: {
  stylix = {
    enable = true;
    base16Scheme = "${pkgs.base16-schemes}/share/themes/unikitty-dark.yaml";
    image = ../../resources/strikefreedomfirst.png;
    opacity = {
      terminal = 0.8;
      popups = 0.9;
    };
    fonts = {
      monospace = {
        name = "DroidSansM Nerd Font Mono";
        package = pkgs.nerd-fonts.droid-sans-mono;
      };
      sizes = {
        terminal = 17;
        applications = 20;
        desktop = 20;
      };
    };
  };

  age.identityPaths = ["/home/barbatos/.ssh/agenix_enki"];
  # agenix decrypts during early activation; mount /home in the initrd so the identity exists.
  fileSystems."/home".neededForBoot = true;
  age.secrets.nordToken = {
    file = ../../secrets/nordToken.age;
    mode = "0400";
  };
  services.wgnord = {
    enable = true;
    country = "canada";
  };

  services.tailscale.enable = true;

  # No thermald: it is Intel-only and exits with "Unsupported cpu model" on this Ryzen.
  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      # asusd also switches profile/EPP on AC changes (Quiet + Power on battery). Use the
      # same values here, otherwise whichever runs last wins.
      PLATFORM_PROFILE_ON_AC = "performance";
      PLATFORM_PROFILE_ON_BAT = "quiet";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_BOOST_ON_AC = "1";
      CPU_BOOST_ON_BAT = "0";
      PCIE_ASPM_ON_BAT = "powersupersave";
      # Keep global USB autosuspend but avoid suspending the Bluetooth controller.
      USB_EXCLUDE_BTUSB = "1";
    };
  };

  nix.settings = {
    experimental-features = ["nix-command" "flakes" "dynamic-derivations"];
    trusted-users = ["root" "barbatos"];
    # Default (16 jobs x all cores) OOMs on CUDA builds (nvcc/cicc) with 30G and no swap.
    max-jobs = 4;
    cores = 4;
    # The default 25 parallel downloads saturate the wifi; DNS lookups to the router
    # then time out and substitutions fail with "no substituter can build it".
    http-connections = 8;
    filetransfer-retry-attempts = 10;
    substituters = [
      "https://cache.nixos-cuda.org"
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      "https://codex-cli.cachix.org"
      "https://install.determinate.systems"
    ];
    trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "codex-cli.cachix.org-1:1Br3H1hHoRYG22n//cGKJOk3cQXgYobUel6O8DgSing="
      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
    ];
  };
  # CUDA-enabled ComfyUI on http://127.0.0.1:8188; state/models in /var/lib/comfyui.
  # Not started at boot so the dGPU can sleep: `sudo systemctl start comfyui`.
  services.comfyui = {
    enable = true;
    package =
      (import pkgs.path {
        inherit (pkgs.stdenv.hostPlatform) system;
        config = {
          allowUnfree = true;
          cudaSupport = true;
        };
      }).comfyui;
  };
  systemd.services.comfyui.wantedBy = lib.mkForce [];
  # A CUDA context keeps the dGPU powered, so stop comfyui when AC is unplugged.
  # It can still be started by hand on battery.
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="ACAD", ATTR{online}=="0", RUN+="${pkgs.systemd}/bin/systemctl --no-block stop comfyui.service"
  '';
  # No disk swap; compressed RAM swap gives big builds some headroom before the OOM killer.
  zramSwap.enable = true;
  services.supergfxd.enable = true;
  systemd.services.supergfxd.path = [pkgs.pciutils];
  services.asusd.enable = true;
  imports = [
    ../../modules/ai-agents.nix
    ./hardware-configuration.nix
    ./nvidia.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  programs.zsh.enable = true;

  fonts = {
    fontconfig = {
      enable = true;
      subpixel.lcdfilter = "default";
      subpixel.rgba = "rgb";
      antialias = true;
      hinting = {
        enable = true;
        autohint = true;
        style = "full";
      };
    };
    enableDefaultPackages = true;
    packages = with pkgs; [
      nerd-fonts.fira-code
      nerd-fonts.droid-sans-mono
    ];
  };

  programs.hyprland = {
    enable = true;
    withUWSM = true;
    xwayland.enable = true;
  };

  services.blueman.enable = true;

  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };

  services.displayManager.sddm = {
    enable = true;

    wayland = {
      enable = true;
    };

    enableHidpi = true;
  };

  services.xserver = {
    enable = true;
    xkb = {
      layout = "us";
      options = "ctrl:nocaps";
    };
  };

  virtualisation.docker = {
    enable = true;
    # Socket-activated: starts on first use of the docker CLI.
    enableOnBoot = false;
    # Docker's default 172.17-31.0.0/16 bridges collide with inflight/hotel wifi (aainflight.com
    # uses 172.16-19.x), which sends captive-portal traffic to a bridge. 198.18.0.0/15 is
    # reserved for benchmarking, so real networks shouldn't use it.
    daemon.settings = {
      bip = "198.18.0.1/24";
      default-address-pools = [
        {
          base = "198.18.0.0/15";
          size = 24;
        }
      ];
    };
  };
  # Networks created before the pool change keep their 172.x subnets. Ignore the routes of
  # bridges with no running containers so they can't shadow the wifi.
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.ignore_routes_with_linkdown" = 1;
    "net.ipv4.conf.default.ignore_routes_with_linkdown" = 1;
  };

  users.users.barbatos = {
    isNormalUser = true;
    home = "/home/barbatos";
    extraGroups = ["wheel" "networkmanager" "docker" "audio" "video" "render" "input" "rfkill" "i2c"];
    shell = pkgs.zsh;
  };

  services.resolved.enable = true;
  services.chrony.enable = true;
  # geoclue/beacondb has no AP coverage here and its IP fallback (DB-IP Lite)
  # misplaces this IP in Boston. tzupdate resolves the same IP correctly.
  services.automatic-timezoned.enable = false;
  services.tzupdate = {
    enable = true;
    timer.interval = "hourly";
  };
  networking = {
    dhcpcd.enable = false;
    hostName = "enki";
    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      # Wifi power saving is left to TLP: off on AC, on on battery.
      wifi.scanRandMacAddress = false;
    };
  };

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    font = "Lat2-Terminus16";
    useXkbConfig = true; # use xkb.options in tty.
  };

  services = {
    printing.enable = true;
    envfs.enable = true;
  };

  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # Keep a fixed 48k clock for Bluetooth while avoiding large playback delay.
    extraConfig.pipewire."92-bluetooth-playback-balance" = {
      context.properties = {
        default.clock.rate = 48000;
        default.clock.allowed-rates = [48000];
        default.clock.quantum = 1024;
        default.clock.min-quantum = 256;
        default.clock.max-quantum = 2048;
      };
    };
    extraConfig.pipewire-pulse."92-browser-playback-balance" = {
      "pulse.properties" = {
        # Reduce AV sync delay while keeping enough headroom to avoid underruns.
        "pulse.min.req" = "256/48000";
        "pulse.default.req" = "512/48000";
        "pulse.default.frag" = "1024/48000";
        "pulse.default.tlength" = "4096/48000";
      };
    };

    # Better Bluetooth audio codecs
    wireplumber.extraConfig.bluetoothEnhancements = {
      "monitor.bluez.properties" = {
        # Keep Bluetooth audio on A2DP profiles only (no HFP/HSP telephony switching).
        "bluez5.roles" = ["a2dp_sink" "a2dp_source"];
        "bluez5.enable-msbc" = true;
        # Keep browser/call apps from forcing HFP profile changes.
        "bluez5.autoswitch-profile" = false;
      };
    };
  };

  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = ["barbatos"];
  };
  programs.dconf.enable = true;
  programs.nix-ld.enable = true;
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
    # proton-ge for battle.net/hearthstone as a non-steam game
    extraCompatPackages = [pkgs.proton-ge-bin];
    # dotnet48 + Hearthstone Deck Tracker (HSReplay overlay) live in the battle.net prefix
    protontricks.enable = true;
  };
  hardware.i2c.enable = true;

  environment.systemPackages =
    (import ./packages.nix {inherit pkgs;}).core
    ++ [
      (pkgs.writeTextFile {
        name = "sddm-theme-config";
        destination = "/share/sddm/themes/breeze/theme.conf.user";
        text = ''
          [General]
          background=${../../resources/strikefreedomfirst.png}
          type=image
        '';
      })
      inputs.ghostty.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    LD_LIBRARY_PATH = "${pkgs.openssl.out}/lib";
  };

  environment.pathsToLink = ["/share/zsh"];
  system.stateVersion = "24.05";
}
