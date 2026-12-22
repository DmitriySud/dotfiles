{
  config,
  lib,
  pkgs,
  pkgsUnstable,
  ...
}:
let 
  ssh-devmachine-wrapper =
    pkgs.writeShellScriptBin "lastochka-byobu" ''
      if [ -z "''${__NIXOS_SET_ENVIRONMENT_DONE:-}" ] && [ -e /etc/set-environment ]; then
        . /etc/set-environment
      fi

      trap 'exit 130' INT
      trap 'exit 143' TERM
      trap 'exit 129' HUP

      while true; do
        # Keep the transport independent of any existing SSH control master.
        ssh -t \
          -o ControlPath=none \
          -o ServerAliveInterval=15 \
          -o ServerAliveCountMax=3 \
          -o ConnectTimeout=10 \
          -o ConnectionAttempts=1 \
          lastochka byobu
        ssh_status=$?

        # A normal Byobu detach or exit should close the launcher.
        if [ "$ssh_status" -ne 255 ]; then
          exit "$ssh_status"
        fi

        printf '\nSSH connection lost. Retrying in 5 seconds; press Ctrl+C to stop.\n'
        sleep 5
      done
    '';

  ## not working; need to rewrite to lua
  lid-open-wrapper = 
    pkgs.writeShellScriptBin "lid-open" ''
      LAPTOP_MONITOR="eDP-1"

      hyprctl keyword monitor "$LAPTOP_MONITOR, preferred, 0x0, 2"
    '';
  lid-close-wrapper = 
    pkgs.writeShellScriptBin "lid-open" ''
      LAPTOP_MONITOR="eDP-1"
      MONITOR_COUNT=$(hyprctl monitors all | grep -c "^Monitor ")

      if [ "$MONITOR_COUNT" -gt 1 ]; then
          hyprctl keyword monitor "$LAPTOP_MONITOR, disable"
      fi
    '';

in {
  imports = [
    ../home-desktop.nix
    ../../modules/codex
    ../../modules/claude-code
    ../../modules/herdr
  ];

  my.home-base.git-email = "dmitriy.sudakov2001@gmail.com";
  my.home-base.enableBrightness = true;
  my.firefox.proxy.enable = false;
  my.byobu.persistSessions = true;
  my.codex.enable = true;
  my.claude-code.enable = true;
  my.herdr.enable = true;

  my.keyboard.devices = {
    builtin = "thinkpad-p16v";
    k02 = "ergohaven";
    k03 = "ergohaven";
  };

  # Portal 1.5.0 fixes screencopy freezes after buffer exhaustion.
  # Home Manager 26.05 still passes a hyprland override that 1.5.0 no longer accepts.
  wayland.windowManager.hyprland.portalPackage = lib.mkIf (!config.submoduleSupport.enable) (
    lib.makeOverridable ({ hyprland ? null }: pkgsUnstable.xdg-desktop-portal-hyprland) { }
  );

  my.hyprland = {
    enable = true;
    lock.backend = lib.mkIf (!config.submoduleSupport.enable) "swaylock";

    monitors = ''
      hl.monitor({
          output = "eDP-1",
          mode = "preferred",
          position = "0x0",
          scale = "2",
      })

      hl.monitor({
          output = "DP-4",
          mode = "preferred",
          position = "auto-right",
          scale = "2",
      })

    '';

    workspaces = ''
      hl.workspace_rule({
          workspace = "1",
          monitor = "eDP-1",
      })

      hl.workspace_rule({
          workspace = "2",
          monitor = "eDP-1",
      })

      hl.workspace_rule({
          workspace = "3",
          monitor = "eDP-1",
      })

      hl.workspace_rule({
          workspace = "4",
          monitor = "eDP-1",
      })

      hl.workspace_rule({
          workspace = "5",
          monitor = "eDP-1",
      })

      hl.workspace_rule({
          workspace = "6",
          monitor = "DP-4",
      })

      hl.workspace_rule({
          workspace = "7",
          monitor = "DP-4",
      })

      hl.workspace_rule({
          workspace = "8",
          monitor = "DP-4",
      })

      hl.workspace_rule({
          workspace = "9",
          monitor = "DP-4",
      })

      hl.workspace_rule({
          workspace = "10",
          monitor = "DP-4",
      })
    '';

  };
  my.alacritty.fontSize = 8.0;
  home.pointerCursor = {
    gtk.enable = true;
    x11.enable = true;
    package = pkgs.adwaita-icon-theme;
    name = "Adwaita";
    size = 32;
  };

  home.packages = [
    ssh-devmachine-wrapper
    pkgs.zoom-us

    pkgs.slurp # Нужен для выбора области экрана в некоторых композиторах
  ];

  # Keep new worktrees alongside existing ones for gowt and Byobu.
  xdg.configFile."arc/config".text = ''
    [worktree]
        base-dir = ~/arcadia-wt
  '';

  xdg.desktopEntries.lastochka-byobu = {
    name = "Lastochka Byobu";
    comment = "Open SSH session to lastochka in byobu";
    exec = "alacritty -o \"window.startup_mode='Fullscreen'\" -e lastochka-byobu";
    terminal = false;
    type = "Application";
    categories = [ "Network" "TerminalEmulator" ];
  };

  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs           # Захват экрана для wlroots-композиторов (Sway, Hyprland)
      obs-pipewire-audio-capture # Захват аудио через PipeWire
    ];
  };

}
