{ pkgs }:
let
  mkKeymap =
    name:
    {
      symbols,
      types ? "",
    }:
    pkgs.writeText "${name}.xkb" ''
      xkb_keymap {
        xkb_keycodes { include "evdev+aliases(qwerty)" };
        xkb_types {
          include "complete"
          ${types}
        };
        xkb_compat { include "complete" };
        xkb_symbols {
          ${symbols}
        };
      };
    '';

  common = ''
    include "pc+us+ru(winkeys):2+inet(evdev)"
    ${builtins.readFile ./xkb/common.symbols}
  '';
in
{
  standard = mkKeymap "standard" {
    symbols = ''include "pc+us+ru:2+inet(evdev)+group(caps_toggle)"'';
  };

  ergohaven = mkKeymap "ergohaven" {
    symbols = common + builtins.readFile ./xkb/ergohaven.symbols;
  };

  thinkpad-p16v = mkKeymap "thinkpad-p16v" {
    types = builtins.readFile ./xkb/thinkpad-p16v.types;
    symbols = common + builtins.readFile ./xkb/thinkpad-p16v.symbols;
  };
}
