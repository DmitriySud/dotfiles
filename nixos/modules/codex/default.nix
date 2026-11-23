{ config, lib, pkgs, ... }:

let
  cfg = config.my.codex;
  codex = pkgs.callPackage ../../packages/codex { };
in
{
  options.my.codex = {
    enable = lib.mkEnableOption "codex-agent";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      codex
      # The work laptop's AppArmor profile grants user namespaces to /nix/store/*/bin/bwrap.
      pkgs.bubblewrap
    ];
    #home.file.".codex/config.toml".source = ./config.toml;
  };
}
