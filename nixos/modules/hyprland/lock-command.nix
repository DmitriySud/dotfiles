{
  pkgs,
  locker,
  hyprctl,
  layoutIndex,
}:
let
  inherit (pkgs) lib;
  startLocker = pkgs.writeShellScript "start-locker" ''
    ${lib.optionalString (layoutIndex != null) ''
      if ! ${lib.escapeShellArg hyprctl} switchxkblayout all ${toString layoutIndex}; then
        echo "lock: could not switch keyboard layout, locking anyway" >&2
      fi
    ''}
    exec ${lib.escapeShellArg locker}
  '';
in
pkgs.writeShellApplication {
  name = "lock";
  text = ''
    # Keep the guard until the foreground locker exits, even if it closes inherited FDs.
    guard="$XDG_RUNTIME_DIR/hyprland-lock-''${HYPRLAND_INSTANCE_SIGNATURE:-default}"
    exec ${lib.getExe' pkgs.util-linux "flock"} --nonblock --conflict-exit-code 0 --close \
      "$guard" ${startLocker}
  '';
}
