{ pkgs, editorCommand }:
pkgs.writeShellScript "omp-editor" ''
  # Keep Neovim's state and plugin data inside the sandbox, not the host home.
  export XDG_DATA_HOME="$TMP/editor/data"
  export XDG_STATE_HOME="$TMP/editor/state"
  ${pkgs.coreutils}/bin/mkdir -p "$XDG_DATA_HOME" "$XDG_STATE_HOME/nvim/undo" || exit 1
  # Host tmux status-line integration is unavailable inside the sandbox.
  exec ${pkgs.lib.escapeShellArg editorCommand} \
    --cmd 'let g:loaded_tpipeline = 1' \
    -c 'let &undodir = $XDG_STATE_HOME . "/nvim/undo//"' "$@"
''
