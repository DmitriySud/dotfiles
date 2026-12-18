{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.byobu;
  resurrect = pkgs.tmuxPlugins.resurrect.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (pkgs.replaceVars ./resurrect.patch {
        resumeCommand = "${pkgs.python3}/bin/python3 ${./codex_resume.py}";
        restoreArc = "${pkgs.python3}/bin/python3 ${./restore_arc.py}";
        flock = lib.getExe' pkgs.util-linux "flock";
      })
    ];
    doCheck = true;
    nativeCheckInputs = (old.nativeCheckInputs or [ ]) ++ [ pkgs.python3 ];
    checkPhase = ''
      runHook preCheck
      cp ${./codex_resume.py} codex_resume.py
      cp ${./restore_arc.py} restore_arc.py
      PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD" python3 ${./tests/test_codex_resume.py}
      PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD" python3 ${./tests/test_restore_arc.py}
      runHook postCheck
    '';
  });
  # The default server, cppdev and godev each have their own snapshot directory.
  continuum = pkgs.tmuxPlugins.continuum.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      # Let tmux finish starting its client before the background restore runs.
      substituteInPlace continuum.tmux \
        --replace-fail 'if ! another_tmux_server_running; then' 'if [ -n "$(get_tmux_option @resurrect-dir)" ]; then' \
        --replace-fail '"$CURRENT_DIR/scripts/continuum_restore.sh" &' \
          '"$CURRENT_DIR/scripts/continuum_restore.sh" </dev/null >/dev/null 2>&1 &'
      # A quick detach during Continuum's startup delay must keep the last snapshot.
      substituteInPlace scripts/continuum_restore.sh \
        --replace-fail 'auto_restore_enabled && ! another_tmux_server_running_on_startup' 'auto_restore_enabled' \
        --replace-fail 'sleep 1' \
          'if [ -f "$(get_tmux_option @resurrect-dir)/last" ]; then
            set_tmux_option @byobu-restore-pending on
          fi
          sleep 1'
    '';
  });
  persistence = ''
    # Plain tmux and Byobu share a server and must agree on pane numbering.
    set -g base-index 1
    set -g pane-base-index 1
    set -gF @resurrect-dir "${config.xdg.stateHome}/byobu/resurrect/#{b:socket_path}"
    set -g @resurrect-default-processes '"codex resume"'
    set -g @continuum-save-interval 5
    set -g @continuum-restore on
    run-shell "${resurrect.rtp}"
    run-shell "${continuum.rtp}"
    set-hook -g client-detached[50] 'run-shell -b "${resurrect}/share/tmux-plugins/resurrect/scripts/save.sh quiet"'
  '';
  extrakto = pkgs.tmuxPlugins.extrakto.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./extrakto-files.patch ];
    postPatch = (old.postPatch or "") + ''
      cp ${./extrakto_files.py} extrakto_files.py
    '';
    doCheck = true;
    nativeCheckInputs = (old.nativeCheckInputs or [ ]) ++ [ pkgs.python3 ];
    checkPhase = ''
      runHook preCheck
      PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD" python3 ${./tests/test_extrakto_files.py}
      runHook postCheck
    '';
  });
in
{
  options.my.byobu = {
    enable = lib.mkEnableOption "Byobu configuration (links ~/.byobu/* and installs byobu)";
    persistSessions = lib.mkEnableOption "automatic tmux layout and Codex session recovery";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.byobu
      pkgs.tmux
    ];

    home.file.".byobu/color.tmux".source = ./files/color.tmux;
    home.file.".byobu/.reuse-session".source = ./files/.reuse-session;
    xdg.configFile."tmux/tmux.conf" = lib.mkIf cfg.persistSessions { text = persistence; };
    home.file.".byobu/.tmux.conf".text = builtins.readFile ./files/.tmux.conf + ''

      # Press prefix + F to select existing files from pane text; Enter copies.
      # Byobu uses prefix + Tab for switching panes.
      set -g @extrakto_key F
      set -g @extrakto_grab_area recent
      set -g @extrakto_filter_order file
      set -g @extrakto_fzf_layout default
      set -g @extrakto_clip_tool_run tmux_osc52
      run-shell "${extrakto.rtp}"
    '' + lib.optionalString cfg.persistSessions ''
      source-file "${config.xdg.configHome}/tmux/tmux.conf"
    '';
  };
}
