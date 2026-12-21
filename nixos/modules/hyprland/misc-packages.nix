{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.hyprland;
in
{
  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      waybar
      wofi
      hypridle
      hyprpaper
      hyprshot
      wl-clipboard
      swayimg
      nemo
      cliphist
      networkmanagerapplet
      blueman
      pavucontrol
      pamixer
      vial
    ];
  };
}
