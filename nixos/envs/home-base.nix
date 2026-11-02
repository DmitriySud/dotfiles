{
  config,
  lib,
  pkgs,
  username,
  ...
}:

with lib;
let
  cfg = config.my.home-base;
in
{
  imports = [
    ../modules/syncthing
    ../modules/passes
    ../modules/totp
  ];

  options.my.home-base = {
    enableBrightness = mkOption {
      type = types.bool;
      default = false;
      description = "Enable brightness control and bindings";
    };

    git-email = mkOption {
      description = "Global git email";
    };
  };

  config = {
    my.syncthing.enable = true;
    my.syncthing.storage-dir = "${config.home.homeDirectory}/.local/state/sync";

    my.passes.enable = true;
    my.passes.identityFile = "${config.home.homeDirectory}/.config/age/keys.txt";
    my.passes.passwordStoreDir = "${config.home.homeDirectory}/repos/dotfiles/nixos/passes";

    my.totp.enable = true;
    my.totp.prefix = "totp";

    home.username = username;
    home.homeDirectory = "/home/${username}";
    home.stateVersion = "26.05";

    home.sessionVariables = {
      SSH_ASKPASS_REQUIRE = "prefer";
    };

    programs.git = {
      enable = true;
      settings = {
        user.name = "Dmitriy Sudakov";
        user.email = cfg.git-email;

        pull.rebase = false;
        pull.ff = "only";

        core.editor = "nvim";

        #merge.tool = vimdiff;
        #merge.conflictstyle = "diff3";

        #mergetool = {
        #    keepBackup = false;
        #    prompt = false;
        #    vimdiff.cmd = "nvim  -d $MERGED $LOCAL $BASE $REMOTE -c 'wincmd J | wincmd ='";
        #};

        color.ui = "auto";
      };
    };

    programs.ssh = {
      enable = true;
      extraConfig = ''
        CanonicalDomains sdc.yandex.net ssh.sdc.yandex.net yp-c.yandex.net sas.yp-c.yandex.net vla.yp-c.yandex.net
        CanonicalizeHostname yes
      '';
      settings = {
        "*.yandex.net" = {
          # "ForwardAgent" = "~/.skotty/sock/sudo.sock";
          "IdentityAgent" = "~/.skotty/sock/default.sock";
        };

        "*" = {
          AddKeysToAgent = "4h";
          ForwardAgent = "yes";
        };
        "martin" = {
          hostname = "92570.koara.live";
          user = "dsudakov";
          identityFile = "~/.ssh/id_ed25519_ya_cloud";
        };

        "*.sourcecraft.dev" = {
          user = "dyusudakov";
          identityFile = "~/.ssh/id_ed25519_gh";
          identitiesOnly = true;
        };

        "github.com" = {
          user = "git";
          identityFile = "~/.ssh/id_ed25519_gh";
          identitiesOnly = true;
        };
      };
    };

    programs.home-manager.enable = true;

  };
}
