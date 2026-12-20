{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.hyprland;
  hyprPlugins =
    lib.optional cfg.hypridle.enable pkgs.hypridle
    ++ lib.optional cfg.hyprpaper.enable pkgs.hyprpaper
    ++ lib.optional cfg.hyprlock.enable pkgs.hyprlock;

  brightnessControlBinds = lib.optionalString cfg.enableBrightness ''
    hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"))
    hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl s +10%"))
  '';
  passWofiSubmap = lib.optionalString config.my.passWofi.enable ''
    hl.bind(mod .. " + P", hl.dsp.submap("pass-wofi"))

    hl.define_submap("pass-wofi", "reset", function()
        hl.bind("P", hl.dsp.exec_cmd("pass-pass"))
        hl.bind("L", hl.dsp.exec_cmd("pass-login"))
        hl.bind("O", hl.dsp.exec_cmd("pass-pass-by-login"))
        hl.bind("A", hl.dsp.exec_cmd("totp-entry"))
        hl.bind("Escape", hl.dsp.submap("reset"))
        hl.bind("catchall", hl.dsp.submap("reset"))
    end)
  '';
  groupWorkspaceScript = ".config/hypr/scripts/group-workspace.sh";
  groupWorkspaceScriptPath = "~/${groupWorkspaceScript}";

  keyboard = config.my.keyboard;
  # Ergohaven exposes two keyboard interfaces as well as separate media controls.
  keyboardNames = {
    builtin = [ "at-translated-set-2-keyboard" ];
    k02 = [
      "ergohaven-k:02"
      "ergohaven-k:02-keyboard"
    ];
    k03 = [
      "ergohaven-k:03-pro-65mm"
      "ergohaven-k:03-pro-65mm-keyboard"
    ];
  }
  // cfg.keyboardDevices;

  namesFor =
    id:
    keyboardNames.${id}
      or (throw "Unknown keyboard '${id}'. Set my.hyprland.keyboardDevices.${id} in home.nix.");

  thinkpadNames = lib.concatMap namesFor (
    lib.attrNames (lib.filterAttrs (_: mapName: mapName == "thinkpad-p16v") keyboard.devices)
  );

  vpn-switch-wrapper = 
    pkgs.writeShellScriptBin "vpn-switch" ''
      #!/usr/bin/env bash
      set -euo pipefail

      if [[ $# -ne 1 ]]; then
        echo "Usage: $0 <connection-name>"
        exit 1
      fi

      CONN_NAME="$1"

      # Check if the connection exists
      if ! nmcli -t -f NAME connection show | grep -Fxq "$CONN_NAME"; then
        echo "Connection not found: $CONN_NAME"
        exit 1
      fi

      # Check if the connection is currently active/up
      if nmcli -t -f NAME connection show --active | grep -Fxq "$CONN_NAME"; then
        echo "Connection is up. Bringing it down..."
        nmcli connection down "$CONN_NAME"
      else
        echo "Connection is down. Bringing it up..."
        nmcli connection up "$CONN_NAME"
      fi
    '';
in
{
  options.my.hyprland = {
    enable = lib.mkEnableOption "Hyprland stack";

    keyboardDevices = lib.mkOption {
      type = lib.types.attrsOf (lib.types.nonEmptyListOf lib.types.str);
      default = { };
      example.builtin = [ "at-translated-set-2-keyboard" ];
      description = "Override the Hyprland names for logical keyboards in my.keyboard.devices.";
    };

    monitors = lib.mkOption {
      type = lib.types.str;
      default = [ "eDP-1,preferred,0x0,1" ];
    };

    workspaces = lib.mkOption {
      type = lib.types.str;
    };

    extraBinds = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };

    enableBrightness = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable brightness control";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.jq
      pkgs.hyprland
      pkgs.hyprshot

      vpn-switch-wrapper
    ];

    home.file.${groupWorkspaceScript} = {
      executable = true;
      source = ./scripts/group-wrokspace.sh;
    };

    xdg.portal = {
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      config.hyprland.default = [ "hyprland" "gtk" ];
    };

    # Standalone Home Manager cannot rely on the host's systemd service search
    # path including the Nix profile. NixOS registers these services itself.
    xdg.configFile = lib.mkIf (!config.submoduleSupport.enable) {
      "systemd/user/xdg-desktop-portal.service".source =
        "${pkgs.xdg-desktop-portal}/share/systemd/user/xdg-desktop-portal.service";
      "systemd/user/xdg-desktop-portal-hyprland.service".source =
        "${config.wayland.windowManager.hyprland.finalPortalPackage}/share/systemd/user/xdg-desktop-portal-hyprland.service";
      "systemd/user/xdg-desktop-portal-gtk.service".source =
        "${pkgs.xdg-desktop-portal-gtk}/share/systemd/user/xdg-desktop-portal-gtk.service";
    };


    wayland.windowManager.hyprland = {
      enable = true;
      systemd.enable = true;
      xwayland.enable = true;
      plugins = hyprPlugins;

      settings = {
        config.input = {
          kb_file = "${keyboard.files.default}";
          follow_mouse = 1;
          touchpad.natural_scroll = false;
        };
        device = lib.concatMap (
          id:
          map (name: {
            inherit name;
            kb_file = "${keyboard.files.devices.${id}}";
          }) (namesFor id)
        ) (lib.attrNames keyboard.devices);
      };

      extraConfig = ''
        hl.on("hyprland.start", function ()
          hl.exec_cmd("skotty start")
        end)

        local mod = "SUPER"
        hl.animation({
            leaf = "workspaces",
            enabled = false,
            speed = 1,
            bezier = "default",
        })
        hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd("alacritty -e byobu"))
        hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd("wofi --show drun"))
        hl.bind(mod .. " + Q", hl.dsp.window.close())
        hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
        hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
        hl.bind(mod .. " + SHIFT + I", hl.dsp.exec_cmd("lock"))
        hl.bind(mod .. " + h", hl.dsp.focus({ direction = "left" }))
        hl.bind(mod .. " + l", hl.dsp.focus({ direction = "right" }))
        hl.bind(mod .. " + k", hl.dsp.focus({ direction = "up" }))
        hl.bind(mod .. " + j", hl.dsp.focus({ direction = "down" }))
        hl.bind(mod .. " + SHIFT + h", hl.dsp.window.move({ direction = "l" }))
        hl.bind(mod .. " + SHIFT + l", hl.dsp.window.move({ direction = "r" }))
        hl.bind(mod .. " + SHIFT + k", hl.dsp.window.move({ direction = "u" }))
        hl.bind(mod .. " + SHIFT + j", hl.dsp.window.move({ direction = "d" }))
        hl.bind(mod .. " + 1", hl.dsp.focus({ workspace = 1 }))
        hl.bind(mod .. " + 2", hl.dsp.focus({ workspace = 2 }))
        hl.bind(mod .. " + 3", hl.dsp.focus({ workspace = 3 }))
        hl.bind(mod .. " + 4", hl.dsp.focus({ workspace = 4 }))
        hl.bind(mod .. " + 5", hl.dsp.focus({ workspace = 5 }))
        hl.bind(mod .. " + 6", hl.dsp.focus({ workspace = 6 }))
        hl.bind(mod .. " + 7", hl.dsp.focus({ workspace = 7 }))
        hl.bind(mod .. " + 8", hl.dsp.focus({ workspace = 8 }))
        hl.bind(mod .. " + 9", hl.dsp.focus({ workspace = 9 }))
        hl.bind(mod .. " + 0", hl.dsp.focus({ workspace = 10 }))
        hl.bind(mod .. " + SHIFT + 1", hl.dsp.window.move({ workspace = 1 }))
        hl.bind(mod .. " + SHIFT + 2", hl.dsp.window.move({ workspace = 2 }))
        hl.bind(mod .. " + SHIFT + 3", hl.dsp.window.move({ workspace = 3 }))
        hl.bind(mod .. " + SHIFT + 4", hl.dsp.window.move({ workspace = 4 }))
        hl.bind(mod .. " + SHIFT + 5", hl.dsp.window.move({ workspace = 5 }))
        hl.bind(mod .. " + SHIFT + 6", hl.dsp.window.move({ workspace = 6 }))
        hl.bind(mod .. " + SHIFT + 7", hl.dsp.window.move({ workspace = 7 }))
        hl.bind(mod .. " + SHIFT + 8", hl.dsp.window.move({ workspace = 8 }))
        hl.bind(mod .. " + SHIFT + 9", hl.dsp.window.move({ workspace = 9 }))
        hl.bind(mod .. " + SHIFT + 0", hl.dsp.window.move({ workspace = 10 }))
        hl.bind(mod .. " + ALT + G", hl.dsp.exec_cmd("~/.config/hypr/scripts/group-workspace.sh"))
        hl.bind(mod .. " + G", hl.dsp.group.toggle())
        hl.bind(mod .. " + TAB", hl.dsp.group.next())
        hl.bind(mod .. " + ALT + TAB", hl.dsp.group.prev())
        hl.bind(mod .. " + ALT + h", hl.dsp.window.move({ direction = "l", group_aware = true }))
        hl.bind(mod .. " + ALT + l", hl.dsp.window.move({ direction = "r", group_aware = true }))
        hl.bind(mod .. " + ALT + k", hl.dsp.window.move({ direction = "u", group_aware = true }))
        hl.bind(mod .. " + ALT + j", hl.dsp.window.move({ direction = "d", group_aware = true }))
        hl.bind(mod .. " + CTRL + h", hl.dsp.window.resize({ x = -50, y = 0, relative = true }))
        hl.bind(mod .. " + CTRL + l", hl.dsp.window.resize({ x = 50, y = 0, relative = true }))
        hl.bind(mod .. " + CTRL + k", hl.dsp.window.resize({ x = 0, y = -50, relative = true }))
        hl.bind(mod .. " + CTRL + j", hl.dsp.window.resize({ x = 0, y = 50, relative = true }))
        hl.bind(mod .. " + PRINT", hl.dsp.exec_cmd("hyprshot -m output"))
        hl.bind(mod .. " + SHIFT + PRINT", hl.dsp.exec_cmd("hyprshot -m region --clipboard-only --freeze"))
        hl.bind(mod .. " + v", hl.dsp.exec_cmd("vpn-switch 'YTeamVPN'"))
        hl.bind("PRINT", hl.dsp.exec_cmd("hyprshot -m window"))

        local thinkpadNames = ${lib.generators.toLua { } thinkpadNames}
        local function bindLayout(shortcut, layerKey, group)
            local command = "hyprctl switchxkblayout all " .. group
            hl.bind(shortcut, hl.dsp.exec_cmd(command))
            if #thinkpadNames > 0 then
                hl.bind(layerKey, hl.dsp.exec_cmd(command), {
                    device = { inclusive = true, list = thinkpadNames },
                })
            end
        end

        -- Holding Caps activates Mod5. Match physical P and ; in both layouts.
        bindLayout("CTRL + ALT + 1", "MOD5 + code:33", 0)
        bindLayout("CTRL + ALT + 2", "MOD5 + code:47", 1)

        hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pactl -- set-sink-volume 0 -10%"))
        hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pactl -- set-sink-volume 0 +10%"))
        hl.bind("XF86AudioMute", hl.dsp.exec_cmd("pactl -- set-sink-mute 0 toggle"))
        hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("pactl -- set-source-mute 0 toggle"))
        ${brightnessControlBinds}
        hl.env("PASSWORD_STORE_DIR", "${config.home.homeDirectory}/repos/dotfiles/nixos/passes")
        hl.env("HYPRCURSOR_THEME", "Adwaita")
        hl.env("HYPRCURSOR_SIZE", "24")


        hl.window_rule({
            match = {
                class = "class: ^(org.telegram.desktop)$",
            },
            workspace = "3",
            -- TODO: manual review — unmapped window rule action: "noborder"
            rounding = 0,
            float = false,
            maximize = true,
        })
        ${config.my.hyprland.monitors}
        ${config.my.hyprland.workspaces}
        ${passWofiSubmap}
        hl.config({
            animations = {
                enabled = true,
            },
            decoration = {
                active_opacity = 1,
                border_part_of_window = false,
                inactive_opacity = 0.900000,
                rounding = 4,
            },
            general = {
                border_size = 3,
                gaps_in = 2,
                gaps_out = 5,
            },
        })
      '';
    };

    home.sessionVariables = {
      XDG_CURRENT_DESKTOP = "Hyprland";
      XDG_SESSION_TYPE = "wayland";
      NIXOS_OZONE_WL = "1";
    };
  };
}
