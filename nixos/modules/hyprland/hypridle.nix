{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.hyprland;
  dpms = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
  flock = lib.getExe' pkgs.util-linux "flock";
  suspendLock = "hypridle-suspend.lock";

  dontSleep = pkgs.writeShellApplication {
    name = "dont-sleep";
    text = ''
      if [[ ! "$*" =~ ^([1-9][0-9]*)[[:blank:]]?(s|sec|seconds?|m|min|minutes?|h|hours?)$ ]]; then
        echo 'Usage: dont-sleep <positive integer> <sec|min|hour> (e.g. dont-sleep 30 min)' >&2
        exit 2
      fi

      duration="''${BASH_REMATCH[1]}''${BASH_REMATCH[2]:0:1}"
      # Each request keeps its own shared lock, even after the terminal closes.
      systemd-run --user --quiet --collect --service-type=exec \
        ${flock} --shared --no-fork "$XDG_RUNTIME_DIR/${suspendLock}" \
        ${lib.getExe' pkgs.coreutils "sleep"} "$duration"
      printf 'Blocking Hypridle suspend for %s.\n' "$duration"
    '';
  };
in
{
  options.my.hyprland.hypridle = {
    enable = lib.mkEnableOption "Hypridle service" // {
      default = true;
    };
    can-suspend = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
  };

  config = lib.mkIf (cfg.enable && cfg.hypridle.enable) {
    home.packages = lib.optional cfg.hypridle.can-suspend dontSleep;

    # Hypridle fires once per idle period. Wait for all requests to expire
    # and cancel the wait if input resumes or Hypridle exits.
    systemd.user.services.hypridle-suspend = lib.mkIf cfg.hypridle.can-suspend {
      Unit = {
        Description = "Suspend after Hypridle timeout and dont-sleep requests expire";
        BindsTo = [ "hypridle.service" ];
        After = [ "hypridle.service" ];
      };
      Service.ExecStart = "${flock} --exclusive --no-fork %t/${suspendLock} systemctl suspend";
    };

    services.hypridle = {
      enable = true;
      settings = {
        general = {
          lock_cmd = cfg.lock.command;
          # Wait for the session lock notification even when the locker is wrapped.
          inhibit_sleep = 3;
          before_sleep_cmd = "loginctl lock-session";
          after_sleep_cmd = dpms "enable";
        };
        listener = [
          {
            timeout = 300;
            on-timeout = "loginctl lock-session";
          }
          {
            timeout = 600;
            on-timeout = dpms "disable";
            on-resume = dpms "enable";
          }
        ]
        ++ lib.optional cfg.hypridle.can-suspend {
          timeout = 900;
          on-timeout = "systemctl --user start hypridle-suspend.service";
          on-resume = "systemctl --user stop hypridle-suspend.service";
        };
      };
    };
  };
}
