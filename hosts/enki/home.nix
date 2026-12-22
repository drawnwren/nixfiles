{
  config,
  pkgs,
  ...
}: let
  onePassPath = "~/.1password/agent.sock";
  btHeadsetMac = "80:C3:BA:4E:8D:CE";
  btIdleDisconnectInterval = "5m";
  cursorTheme = "Numix-Cursor";
  cursorSize = 24;
  wallpaper = ../../resources/strikefreedom_small.gif;
  disconnectHeadsetIfIdle = pkgs.writeShellScript "disconnect-headset-if-idle" ''
    set -eu

    session="$(${pkgs.systemd}/bin/loginctl list-sessions --no-legend | ${pkgs.gawk}/bin/awk -v u="$USER" '$3 == u { print $1; exit }')"
    [ -n "''${session:-}" ] || exit 0

    idle="$(${pkgs.systemd}/bin/loginctl show-session "$session" -p IdleHint --value 2>/dev/null || echo no)"
    [ "$idle" = "yes" ] || exit 0

    ${pkgs.bluez}/bin/bluetoothctl disconnect "${btHeadsetMac}" >/dev/null 2>&1 || true
  '';
  mesaEgl = "/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json";
  # 60Hz and no blur/shadows on battery; restored on AC.
  hyprPowerProfile = pkgs.writeShellScript "hypr-power-profile" ''
    set -u
    apply() {
      ${pkgs.hyprland}/bin/hyprctl eval "hl.monitor({ output = \"eDP-1\", mode = \"2880x1800@$1\", position = \"0x0\", scale = 1 }) hl.config({ decoration = { blur = { enabled = $2 }, shadow = { enabled = $2 } } })"
    }
    last=""
    update() {
      if ${pkgs.systemd}/bin/systemd-ac-power; then now=ac; else now=battery; fi
      [ "$now" = "$last" ] && return
      last=$now
      if [ "$now" = ac ]; then apply 120 true; else apply 60 false; fi
    }
    update
    ${pkgs.systemd}/bin/udevadm monitor --udev --subsystem-match=power_supply | while read -r _; do
      update
    done
  '';
in {
  imports = [../../modules/wren.nix];

  # The HDMI port is wired to the dGPU, so Hyprland needs both GPUs to use it. When logging in
  # on battery with no HDMI display, give it only the iGPU so the dGPU can power off.
  xdg.configFile."uwsm/env-hyprland".text = ''
    if ! ${pkgs.systemd}/bin/systemd-ac-power \
      && ! grep -qx connected /sys/bus/pci/devices/0000:01:00.0/drm/card*/card*-HDMI-A-*/status 2>/dev/null; then
      export AQ_DRM_DEVICES="$(readlink -f /dev/dri/by-path/pci-0000:65:00.0-card)"
      export __EGL_VENDOR_LIBRARY_FILENAMES=${mesaEgl}
    fi
  '';

  # The wallpaper doesn't need the dGPU.
  systemd.user.services.hyprpaper.Service.Environment = ["__EGL_VENDOR_LIBRARY_FILENAMES=${mesaEgl}"];

  systemd.user.services.hypr-power-profile = {
    Unit = {
      Description = "Lower display power use on battery";
      PartOf = ["graphical-session.target"];
      After = ["graphical-session.target"];
      ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
    };
    Service = {
      ExecStart = "${hyprPowerProfile}";
      Restart = "on-failure";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  home.packages = with pkgs; [
    numix-cursor-theme
    brightnessctl
    ddcutil
  ];

  programs.zsh.initContent = pkgs.lib.mkAfter ''
    nix() {
      if [[ "$1" == develop ]]; then
        local arg
        for arg in "$@"; do
          if [[ "$arg" == -c || "$arg" == --command ]]; then
            command nix "$@"
            return
          fi
        done

        command nix "$@" --command ${pkgs.lib.getExe pkgs.zsh}
      else
        command nix "$@"
      fi
    }
  '';

  programs.git = {
    settings = {
      push = {
        autoSetupRemote = true;
      };
      safe = {directory = "/etc/nixos";};
      gpg = {
        format = "ssh";
      };
      "gpg \"ssh\"" = {
        program = "${pkgs.lib.getExe' pkgs._1password-gui "op-ssh-sign"}";
      };
    };
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*".IdentityAgent = onePassPath;
  };
  xdg.mimeApps.defaultApplications = {
    "text/plain" = ["neovide.desktop"];
    "application/pdf" = ["zathura.desktop"];
    "image/*" = ["sxiv.desktop"];
    "image/png" = ["mpv.desktop"];
    "image/jpeg" = ["mpv.desktop"];
    "video/*" = ["mpv.desktop"];
  };

  systemd.user.services.bt-headset-idle-disconnect = {
    Unit = {
      Description = "Disconnect Bluetooth headset when session is idle";
      After = ["graphical-session.target"];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${disconnectHeadsetIfIdle}";
    };
  };

  systemd.user.timers.bt-headset-idle-disconnect = {
    Unit = {
      Description = "Periodic Bluetooth headset idle disconnect check";
    };
    Timer = {
      OnBootSec = btIdleDisconnectInterval;
      OnUnitActiveSec = btIdleDisconnectInterval;
      AccuracySec = "30s";
      Unit = "bt-headset-idle-disconnect.service";
    };
    Install = {
      WantedBy = ["timers.target"];
    };
  };

  programs.waybar = {
    enable = true;
  };

  programs.ghostty = {
    enable = true;
    settings = {
      # background-blur-radius deprecated, use background-opacity instead
      background-opacity = 0.9;
      minimum-contrast = 1.1;
      font-family = "DroidSansM Nerd Font Mono";
      window-decoration = false;
    };
  };

  programs.alacritty = {
    enable = true;
    settings = {
      keyboard.bindings = [
        {
          action = "Copy";
          key = "C";
          mods = "Control|Shift";
        }
        {
          action = "Paste";
          key = "V";
          mods = "Control|Shift";
        }
      ];
    };
  };

  # Create a script to set the wallpaper
  home.file.".local/bin/set-wallpaper" = {
    executable = true;
    text = ''
      #!/usr/bin/env bash
      if pgrep awww-daemon >/dev/null; then
          awww img ${wallpaper}
        else
          (awww-daemon 1>/dev/null 2>/dev/null &) && awww img ${wallpaper}
        fi
    '';
  };

  wayland.windowManager.hyprland = {
    enable = true;
    # uwsm (programs.hyprland.withUWSM) manages the session. HM's integration adds an
    # exec-once that restarts hyprland-session.target, which now has
    # PropagatesStopTo=graphical-session.target and kills the uwsm session on login.
    systemd.enable = false;
    configType = "lua";
    settings = {
      env = [
        {_args = ["XCURSOR_THEME" cursorTheme];}
        {_args = ["XCURSOR_SIZE" (toString cursorSize)];}
        # NVIDIA GL clients: no G-SYNC/VRR.
        {_args = ["__GL_GSYNC_ALLOWED" "0"];}
        {_args = ["__GL_VRR_ALLOWED" "0"];}
      ];

      monitor = [
        {
          output = "eDP-1";
          mode = "2880x1800@120";
          position = "0x0";
          scale = 1;
        }
        {
          output = "HDMI-A-1";
          mode = "3840x2160@120";
          position = "2880x0";
          scale = 1;
          bitdepth = 12;
          vrr = 1;
        }
        {
          output = "";
          mode = "preferred";
          position = "auto";
          scale = 1;
        }
      ];

      device = {
        name = "logitech-usb-receiver";
        sensitivity = 0.6;
      };

      animation = {
        leaf = "global";
        enabled = false;
      };

      config = {
        general = {
          gaps_in = 5;
          gaps_out = 10;
          border_size = 1;
          layout = "dwindle";
        };

        input = {
          kb_options = "ctrl:nocaps";
        };

        decoration = {
          # See https://wiki.hypr.land/Configuring/Basics/Variables/ for more
          inactive_opacity = 0.7;
          rounding = 15;

          blur = {
            enabled = true;
            xray = true;
            size = 4;
            passes = 1;
            new_optimizations = true;
          };

          shadow = {
            range = 30;
            render_power = 4;
            enabled = true;
          };
        };
      };
    };

    # Binds and startup hooks are Lua function calls, which settings can't express as data.
    extraConfig = ''
      local mod = "SUPER"
      local brightnessctl = "${pkgs.brightnessctl}/bin/brightnessctl -d 'amdgpu_bl*'"

      hl.on("hyprland.start", function()
        hl.exec_cmd("${pkgs.mako}/bin/mako")
        hl.exec_cmd("${pkgs.waybar}/bin/waybar")
        hl.exec_cmd("hyprctl setcursor ${cursorTheme} ${toString cursorSize}")
        hl.exec_cmd("if systemd-ac-power; then " .. brightnessctl .. " set 100%; else " .. brightnessctl .. " set 50%; fi")
      end)

      hl.bind(mod .. " + m", hl.dsp.exec_cmd("${pkgs.rofi}/bin/rofi -show drun -show-icons"))
      hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd("${pkgs.ghostty}/bin/ghostty"))
      hl.bind(mod .. " + TAB", hl.dsp.focus({ workspace = "previous" }))
      hl.bind(mod .. " + SHIFT + TAB", hl.dsp.workspace.move({ monitor = "+1" }))
      hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
      hl.bind(mod .. " + f", hl.dsp.window.fullscreen())
      hl.bind(mod .. " + w", hl.dsp.window.close())
      hl.bind(mod .. " + h", hl.dsp.focus({ direction = "left" }))
      hl.bind(mod .. " + j", hl.dsp.focus({ direction = "down" }))
      hl.bind(mod .. " + k", hl.dsp.focus({ direction = "up" }))
      hl.bind(mod .. " + l", hl.dsp.focus({ direction = "right" }))
      hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(brightnessctl .. " set +10%"), { locked = true, repeating = true })
      hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(brightnessctl .. " set 10%-"), { locked = true, repeating = true })

      for i = 1, 10 do
        local key = i % 10 -- workspace 10 is on key 0
        hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
        hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
      end
    '';
  };

  programs.hyprlock.enable = true;

  services.mako = {
    enable = true;
    settings = {
      default-timeout = 2500;
      spacing = 5;
      padding = 10;
      border-radius = 10;
    };
  };

  programs.rofi = {
    enable = true;
    settings.terminal = "ghostty";
  };

  # Enable Stylix integration for ghostty on Linux
  stylix = {
    targets = {
      ghostty.enable = true;
    };
  };

  # Cursor configuration
  home.pointerCursor = {
    enable = true;
    name = cursorTheme;
    package = pkgs.numix-cursor-theme;
    size = cursorSize;
    gtk.enable = true;
    x11.enable = true;
  };

  gtk.enable = true;
}
