{
  pkgs,
  lib,
  config,
  shared,
  ...
}:
let
  sesh = "${pkgs.sesh}/bin/sesh";
  sesh_list = "${sesh} list --icons --hide-attached --hide-duplicates";
  sesh_fzf_recycle_flag = "/tmp/sesh_switch_fzf_kill_last_session_after_switching_temporary";
  recycle_toggle = "\"if [ -f ${sesh_fzf_recycle_flag} ]; then rm ${sesh_fzf_recycle_flag}; else : > ${sesh_fzf_recycle_flag}; fi\"";
  recycle_prefix = "transform-prompt[sh -c '\\''prompt=\"$FZF_PROMPT\"; case \"$prompt\" in \"♻️\"*) base=\"\${prompt#♻️}\" ;; *) base=\"$prompt\" ;; esac; if [ -f ${sesh_fzf_recycle_flag} ]; then printf \"♻️%s\" \"$base\"; else printf \"%s\" \"$base\"; fi'\\'']";
  sesh_switch = pkgs.writeShellScriptBin "sesh_switch_fzf_tmux" ''
    LAST_SESSION=$(tmux display-message -p '#S')

    selection=$(
      ${sesh_list} | ${pkgs.fzf}/bin/fzf-tmux -p 90%,90% \
        --no-sort --ansi --border-label ' sesh ' --prompt '⚡ ' \
        --header '^a ^t ^g ^x ^f ^r ^d' \
        --bind 'tab:down,btab:up' \
        --bind "start:change-prompt[⚡ ]" \
        --bind "ctrl-a:change-prompt[⚡ ]+reload(${sesh_list})+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind "ctrl-t:change-prompt[🪟 ]+reload(${sesh_list} -t)+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind "ctrl-g:change-prompt[⚙️ ]+reload(${sesh_list} -c)+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind "ctrl-x:change-prompt[📁 ]+reload(${sesh_list} -z)+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind "ctrl-f:change-prompt[🔎 ]+reload(${pkgs.fd}/bin/fd -H -d 2 -t d -E .Trash . ~)+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind "ctrl-d:execute-silent(tmux kill-session -t {2..})+change-prompt(⚡ )+reload(${sesh_list})+execute-silent(rm ${sesh_fzf_recycle_flag} || true)" \
        --bind 'ctrl-r:execute-silent(sh -c ${recycle_toggle})+${recycle_prefix}' \
        --preview-window 'right:66%' \
        --preview '${sesh} preview {}'
    )

    ${sesh} connect "$selection"

    if [ -n "$selection" ] && [ -f ${sesh_fzf_recycle_flag} ]; then
      tmux kill-session -t "$LAST_SESSION"
    fi

    rm ${sesh_fzf_recycle_flag} || true
  '';
  pasteImage = pkgs.writeShellApplication {
    name = "tmux-paste-image";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.tmux
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.wl-clipboard ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ pkgs.pngpaste ];
    text = builtins.readFile ./paste-image.sh;
  };
  cliamp = "${pkgs.cliamp}/bin/cliamp";
  palette = config.lib.stylix.colors.withHashtag;

  # for compatibility of vim-tmux-navigator and iris
  isVimPane = pkgs.writeShellScript "is-vim-pane" ''
    shopt -s nocasematch

    pattern='([^[:space:]]+/)?g?\.?(view|l?n?vim?x?|fzf)(diff)?(-wrapped)?'
    root="$1"
    queue=("$root")
    seen=""

    while [ "''${#queue[@]}" -gt 0 ]; do
      pid="''${queue[0]}"
      queue=("''${queue[@]:1}")
      case " $seen " in *" $pid "*) continue ;; esac
      seen="$seen $pid"

      read -r state comm < <(ps -o state=,comm= -p "$pid" 2>/dev/null)
      if [ -n "$state" ] && [[ "$state" != *[TXZ]* ]] && [[ "$comm" =~ ^''${pattern}$ ]]; then
        exit 0
      fi

      for child in $(pgrep -P "$pid" 2>/dev/null); do
        queue+=("$child")
      done
    done

    exit 1
  '';
in
{
  stylix.targets.tmux.enable = true;
  programs.tmux = {
    enable = true;
    sensibleOnTop = false; # temporary fix until https://github.com/tmux-plugins/tmux-sensible/pull/75
    clock24 = true;
    escapeTime = 0;
    keyMode = "vi";
    shortcut = "Space";
    historyLimit = 5000;
    mouse = true;
    plugins = with pkgs.tmuxPlugins; [
      {
        plugin = vim-tmux-navigator;
        extraConfig = # tmux
          ''
            set -g @vim_navigator_mapping_left "M-h"
            set -g @vim_navigator_mapping_right "M-l"
            set -g @vim_navigator_mapping_up "M-k"
            set -g @vim_navigator_mapping_down "M-j"
            set -g @vim_navigator_mapping_prev "M-BSpace"
            set -g @vim_navigator_check "${isVimPane} '#{pane_pid}'"
          '';
      }
      {
        plugin = tmux-fzf;
        extraConfig = # tmux
          ''
            TMUX_FZF_LAUNCH_KEY="C-f"
            # bind-key "a" run-shell -b "${tmux-fzf}/share/tmux-plugins/tmux-fzf/scripts/session.sh switch"
          '';

      }
      better-mouse-mode
      {
        plugin = resurrect;
        extraConfig = # tmux
          ''
            set -g @resurrect-capture-pane-contents 'on'

            set -g @resurrect-strategy-nvim 'session'
            set -g @resurrect-processes '"~nvim->nvim"'
            resurrect_dir="$HOME/.local/share/tmux/resurrect"
            set -g @resurrect-dir $resurrect_dir
            set -g @resurrect-hook-post-save-all 'target=$(readlink -f $resurrect_dir/last); sed "s| --cmd .*-vim-pack-dir||g; s|/etc/profiles/per-user/$USER/bin/||g; s|/home/$USER/.nix-profile/bin/||g;s|/nix/store/.*nvim|nvim|g" $target | ${pkgs.moreutils}/bin/sponge $target'
          '';
      }
      {
        plugin = continuum;
        extraConfig = /* tmux */ ''
          set -g @continuum-restore 'on'
        '';
      }
    ];
    extraConfig =
      with palette; # tmux
      let
        # prefix the session name to the first window
        windowNamePrefix =
          "#{?#{==:#I,#{base-index}},"
          + "#[bg=${base01}]#[fg=${base0D}]#[bold]#S#[fg=${base03}]#[nobold] :"
          + "#[default],"
          + "} ";
        # blank unless the window has been manually renamed
        windowLabel = "#{?automatic-rename,#I,#I:#W}#F";
        # start the popup, then lock its keybinds
        backgroundAudioPopupCmd =
          "tmux has-session -t background-audio 2>/dev/null || tmux new-session -d -s background-audio ${cliamp}"
          + " && tmux set-option -t background-audio prefix None"
          + " && tmux set-option -t background-audio key-table background-audio-root"
          + " && tmux attach-session -t background-audio";
      in
      ''
        # fix colors
        set -g default-terminal "$TERM"
        set-option -sa terminal-overrides ",$TERM*:Tc"

        # Match fzf's rounded, muted borders using the Stylix palette.
        set -g popup-style 'bg=${base00}'
        set -g popup-border-style 'fg=${base03},bg=${base00}'
        set -g popup-border-lines rounded

        # reload config file
        bind r source-file ~/.config/tmux/tmux.conf \; display ".tmux.conf reloaded"

        # disable suspend
        bind C-z resize-pane -Z

        # make selection mode more like vim
        set-window-option -g mode-keys vi
        bind-key -T copy-mode-vi v send-keys -X begin-selection
        bind-key -T copy-mode-vi y send-keys -X copy-selection
        bind-key -T copy-mode-vi r send-keys -X rectangle-toggle
        ${
          if lib.last (lib.splitString "-" pkgs.stdenv.system) == "darwin" then
            # tmux
            ''
              bind -T copy-mode-vi y send -X copy-pipe-and-cancel "reattach-to-user-namespace pbcopy"
              bind-key -T copy-mode-vi MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "pbcopy"
            ''
          else
            ""
        }

        # allow passthrough to let images render correctly with presenterm and nvim zen mode in wezterm
        set -g allow-passthrough on

        # start new panes and windows in the same directory
        bind '"' split-window -c "#{pane_current_path}"
        bind % split-window -h -c "#{pane_current_path}"
        bind c new-window -c "#{pane_current_path}"

        # pane resize shortcuts
        bind -r H resize-pane -L
        bind -r J resize-pane -D
        bind -r K resize-pane -U
        bind -r L resize-pane -R

        # equalize panes
        bind e select-layout -E

        # add/switch/kill sessions
        bind-key "F" run-shell "${sesh_switch}/bin/sesh_switch_fzf_tmux"
        bind-key "C-c" display-popup -E 'echo "project to clone:" && ${sesh} clone --cmdDir "$HOME/projects" $(head -n 1) || tmux display-message "Already exists"'
        bind-key "M-c" display-popup -E 'echo "test to clone:" && ${sesh} clone --cmdDir "$HOME/tests" $(head -n 1) || tmux display-message "Already exists"'
        bind-key "C-S-x" kill-session

        # Read the host clipboard only on an explicit user keypress.
        bind-key C-v run-shell -b '${pasteImage}/bin/tmux-paste-image "#{pane_id}"'

        # set the clipboard via OSC52
        set -g set-clipboard on

        # toggle floating music player, locking down all its other keybinds
        bind-key "P" if-shell "tmux list-clients -t background-audio 2>/dev/null | grep -q ." \
          "detach-client -s background-audio" \
          "display-popup -E -w 80% -h 80% -T '#[align=centre] background-audio ' '${backgroundAudioPopupCmd}'"
        bind-key -T background-audio-root "C-Space" switch-client -T background-audio-leader
        bind-key -T background-audio-leader "P" detach-client
        bind-key -T background-audio-leader "d" detach-client
        bind-key -T background-audio-leader "x" kill-pane
        bind-key -T background-audio-leader "[" copy-mode

        # go to last session/window/pane
        bind-key "C-p" run-shell "${sesh} last || tmux display-message 'No last session'"
        bind-key "C-w" last-window
        bind-key "C-e" last-pane

        # Preserve modified keys for OMP and other CSI-u-aware applications.
        set -g extended-keys on
        set -g extended-keys-format csi-u

        # status line
        set -g status off
        bind -r b set-option status
        set -g status-interval 1
        set -g status-left ""
        set -g status-right ""
        set -g status-keys vi

        # vim-tpipeline
        set -g focus-events on
        set -g status-style bg=default
        set -g status-left-length 99
        set -g status-right-length 99
        set -g status-justify absolute-centre

        set -g window-status-style 'fg=${base05},bg=${base01}'
        set -g window-status-current-style 'fg=${base0B},bg=${base01}'
        set -g window-status-activity-style 'fg=${base05},bg=${base01}'
        set -g window-status-format '${windowNamePrefix}${windowLabel}'
        set -g window-status-current-format '${windowNamePrefix}#[fg=${base0D}]${windowLabel}'

        set -g status-bg \${base01}

        set -g prompt-cursor-style bar

        set -ga update-environment 'KITTY_LISTEN_ON'
      '';
  };
  xdg.configFile."sesh/sesh.toml".text = # toml
    ''
      blacklist = ["background-audio"]

      [default_session]
      startup_command = "tmux set-option status on"
      preview_command = "exa --tree --color=auto --icons=always --git --level 3 {}"

      [[session]]
      name = "home"
      startup_command = "tmux set-option status on"
      path = "~"
      preview_command = "${pkgs.fastfetch}/bin/fastfetch --logo none"

      [[session]]
      name = "configuration"
      startup_command = "tmux rename-window system && tmux set-option status on && git pull"
      preview_command = "git -C ${shared.constants.FLAKE_ROOT_TILDE} log"
      path = "${shared.constants.FLAKE_ROOT_TILDE}"
      windows = [ "nixvim", "secrets" ]

      [[window]]
      name = "nixvim"
      startup_script = "git pull"
      path = "~/.config/nixvim"

      [[window]]
      name = "secrets"
      startup_script = "git pull"
      path = "~/.config/system-secrets"
    '';
}
