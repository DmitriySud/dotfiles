{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.keyboard;
  maps = import ./keymaps.nix { inherit pkgs; };
  mapType = lib.types.enum (builtins.attrNames maps);
in
{
  options.my.keyboard = {
    default = lib.mkOption {
      type = mapType;
      default = "standard";
      description = "XKB keymap for keyboards without an explicit assignment.";
    };

    devices = lib.mkOption {
      type = lib.types.attrsOf mapType;
      default = { };
      example = {
        builtin = "thinkpad-p16v";
        k02 = "ergohaven";
        k03 = "ergohaven";
      };
      description = "Keymaps by logical keyboard name. The desktop resolves physical devices.";
    };

    files.default = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Default XKB keymap file.";
    };

    files.devices = lib.mkOption {
      type = lib.types.attrsOf lib.types.package;
      readOnly = true;
      description = "XKB keymap files by logical keyboard name.";
    };
  };

  config = {
    home.packages = [ pkgs.libxkbcommon ];

    my.keyboard.files = {
      default = maps.${cfg.default};
      devices = lib.mapAttrs (_: name: maps.${name}) cfg.devices;
    };
  };
}
