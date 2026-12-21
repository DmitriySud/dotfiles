{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hyprland.lock;
  useSwaylock = cfg.backend == "swaylock";
  swaylock = "/usr/bin/swaylock";
  image = "${./lockscreen.png}";

  lock = import ./lock-command.nix {
    inherit pkgs;
    inherit (cfg) layoutIndex;
    hyprctl = lib.getExe' config.wayland.windowManager.hyprland.finalPackage "hyprctl";
    locker = if useSwaylock then swaylock else lib.getExe config.programs.hyprlock.package;
  };

  battery = pkgs.writeShellScript "lock-battery" ''
    for file in /sys/class/power_supply/BAT*/capacity; do
      if [[ -r "$file" ]] && read -r level < "$file"; then
        printf 'Заряд %s%%' "$level"
        break
      fi
    done
  '';
in
{
  options.my.hyprland.lock = {
    backend = lib.mkOption {
      type = lib.types.enum [ "hyprlock" "swaylock" ];
      default = "hyprlock";
      description = "Use Hyprlock from Nix or the host's /usr/bin/swaylock.";
    };

    layoutIndex = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.unsigned;
      default = 0;
      description = "Keyboard layout to select on all devices before locking. Set to null to keep the current layout.";
    };

    command = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "Absolute path to the screen lock command shared by Hyprland and Hypridle.";
    };
  };

  config = lib.mkIf config.my.hyprland.enable {
    my.hyprland.lock.command = lib.getExe lock;
    home.packages = [ lock ];

    # Keep the distribution's Swaylock and PAM together on standalone Ubuntu.
    programs.swaylock = lib.mkIf useSwaylock {
      enable = true;
      package = null;
      settings.image = image;
    };

    home.activation.checkSwaylock = lib.mkIf useSwaylock (
      lib.hm.dag.entryBefore [ "writeBoundary" ] ''
        if [[ ! -x ${swaylock} ]]; then
          echo "Missing ${swaylock}. Install it with 'sudo apt install swaylock'." >&2
          exit 1
        fi
      ''
    );

    home.file.".config/hypr/scripts/swaylock-rescue.sh" = lib.mkIf useSwaylock {
      executable = true;
      source = ./scripts/swaylock-rescue.sh;
    };

    programs.hyprlock = lib.mkIf (!useSwaylock) {
      enable = true;
      settings = {
        background = [
          {
            path = image;
            blur_size = 1;
            blur_passes = 3;
          }
        ];
        input-field = {
          size = "500, 200";
          outline_thickness = 3;
          dots_size = 0.33;
          dots_spacing = 0.15;
          dots_center = false;
          fade_on_empty = true;
          placeholder_text = "<i>Input Password...</i>";
          hide_input = false;
          halign = "center";
          valign = "center";
        };
        label = [
          {
            text = "$TIME";
            font_size = 50;
            font_family = "Noto Sans";
            halign = "center";
            valign = "top";
          }
          {
            text = "cmd[update:30000] ${battery}";
            font_size = 22;
            font_family = "Noto Sans";
            halign = "right";
            valign = "top";
            position = "-30, -30";
          }
        ];
      };
    };
  };
}
