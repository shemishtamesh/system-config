{
  config,
  lib,
  pkgs,
  ...
}:
let
  agentDirectory = "${config.home.homeDirectory}/.omp/agent";
  agentHomePath = pkgs.lib.removePrefix "${config.home.homeDirectory}/" agentDirectory;
  runtime = import ./runtime.nix { inherit config pkgs; };
  landstrip = import ./landstrip { inherit pkgs; };
  ccmux = import ./ccmux { inherit pkgs; };
  ccmuxMarkersDir = "${config.home.homeDirectory}/.config/ccmux/session-pids";
  ccmuxExtension = ccmux.mkOmpExtension { markersDir = ccmuxMarkersDir; };
  ccmuxTheme = (pkgs.formats.json { }).generate "ccmux-stylix-theme.json" (
    import ./ccmux/theme.nix { palette = config.lib.stylix.colors.withHashtag; }
  );
  providers = import ./providers.nix { inherit config pkgs; };
  theme = import ./theme.nix { palette = config.lib.stylix.colors.withHashtag; };
  settings = (pkgs.formats.json { }).generate "omp-settings.json" {
    modelRoles.default = "ollama/ornith";
    defaultThinkingLevel = "low";
    setupVersion = 3;
    disabledProviders = [
      "opencode"
      "opencode-go"
    ];
    theme = {
      dark = "stylix";
      light = "stylix";
    };
    symbolPreset = "nerd";
    composer = {
      shape = "band";
      tokenRate = true;
      providerIcon = true;
      usage = true;
      cost = false;
      bar = [
        "mode"
        "path"
        "git"
        "pr"
        "collab"
        "stream"
        "usage"
      ];
    };
    statusLine = {
      preset = "custom";
      separator = "ascii";
      showHookStatus = true;
      compactThinkingLevel = true;
      transparent = true;
      sessionAccent = true;
      contextLine = "embedded";
      leftSegments = [
        "vim"
        "model"
        "mode"
        "path"
        "git"
        "pr"
      ];
      rightSegments = [
        "session_name"
        "usage"
        "context_pct"
      ];
    };
    tui = {
      codeFrame = true;
      codexResetFireworks = true;
      tight = true;
      vimMode = true;
      vimModeDisplay = "icon";
    };
    display = {
      subagentLivePreview = true;
      toolActivity = "concise";
      usage.enabled = false;
    };
    doubleEscapeAction = "rewind";
    input = {
      bareExitOnEmptySession = true;
      confirmClear = "double";
    };
    treeFilterMode = "branches";
    emojiAutocomplete = false;
    toolInterceptor.enabled = false;
    error.notify = "on";
    stt.enabled = false;
    speech.cloud = false;
    magicKeywords.enabled = true;
    autoResume = true;
    startup = {
      quiet = true;
      checkUpdate = false;
    };
    compaction = {
      experimentalContextManagement = true;
      handoffSaveToDisk = false;
    };
    memory.backend = "mnemopi";
    edit.mode = "sloppy";
    bash = {
      allowCompoundCommands = true;
      direnv = "off";
    };
  };
  editor = import ./editor.nix {
    inherit pkgs;
    editorCommand = config.home.sessionVariables.EDITOR;
  };
  # Refresh Nix-managed configuration before each launch.
  # install replaces old symlinks without writing through to the store.
  configShellSetup = ''
    export EDITOR=${editor}
    ${pkgs.coreutils}/bin/install -Dm600 ${settings} \
      ${pkgs.lib.escapeShellArg "${agentDirectory}/config.yml"} || exit 1
    ${pkgs.coreutils}/bin/install -Dm600 ${providers.models} \
      ${pkgs.lib.escapeShellArg "${agentDirectory}/models.yml"} || exit 1
    ${pkgs.coreutils}/bin/install -Dm600 ${ccmuxExtension} \
      ${pkgs.lib.escapeShellArg "${agentDirectory}/extensions/ccmux.js"} || exit 1
    ${pkgs.coreutils}/bin/install -Dm600 ${./speech.ts} \
      ${pkgs.lib.escapeShellArg "${agentDirectory}/extensions/speech.ts"} || exit 1
  '';
  permissions = import ./permissions.nix {
    inherit
      config
      pkgs
      agentDirectory
      ccmuxMarkersDir
      ;
    inherit (runtime) temporaryDirectory;
  };
  launcherShellSetup = ''
    export PATH="${
      pkgs.lib.makeBinPath (
        [ pkgs.python3 ] ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.xdg-dbus-proxy ]
      )
    }:$PATH"

    ${permissions.scrubEnvironment}

    # Bun must not auto-load project secrets after the credential scrub.
    # In the sandbox, a denied .env read also aborts Bun before OMP starts.
    export BUN_OPTIONS="''${BUN_OPTIONS:+$BUN_OPTIONS }--no-env-file"

    # Reintroduce only configured provider keys after the credential scrub.
    # OMP and its child tools inherit these standard provider variables.
    ${providers.shellSetup}

    ${configShellSetup}
    ${pkgs.coreutils}/bin/mkdir -p ${pkgs.lib.escapeShellArg ccmuxMarkersDir} || exit 1

    unset LANDSTRIP_HOST_PID LANDSTRIP_EXPORT_HOST_PID
    ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      export PULSE_SERVER="unix:''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}/pulse/native"
    ''}

    ${runtime.shellSetup}
  '';
  ompUnwrapped = pkgs.writeShellScriptBin "omp-unwrapped" ''
    ${launcherShellSetup}
    exec ${pkgs.omp}/bin/omp "$@"
  '';
  ompWrapper = pkgs.writeShellScriptBin "omp" ''
    ${launcherShellSetup}
    # Prefer piped commands over broad host TTY access. The UI keeps its
    # inherited terminal, but interactive child programs cannot use PTYs.
    export PI_NO_PTY=1
    # Keep macOS stderr on the terminal so OMP can capture native diagnostics
    # in its log while the TUI owns the viewport.
    ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      export LANDSTRIP_EXPORT_HOST_PID=1
      exec 2> >(${pkgs.gnugrep}/bin/grep --text --line-buffered -Ev ${pkgs.lib.escapeShellArg permissions.stderrFilter})
    ''}
    exec ${landstrip}/bin/landstrip run --shield ${
      if pkgs.stdenv.hostPlatform.isDarwin then "seatbelt" else "container"
    } -p ${permissions.landstripPolicy} -- \
      ${pkgs.omp}/bin/omp "$@"
  '';
in
{
  sops.secrets = providers.secretDeclarations;

  # Keep runtime preferences writable; manage the theme and worktree location.
  home.activation.ccmuxTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.writeShellScript "ccmux-stylix-theme" ''
      set -euo pipefail
      preferences=${lib.escapeShellArg "${config.home.homeDirectory}/.config/ccmux/ccmux.json"}
      ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$preferences")"
      temporary="$(${pkgs.coreutils}/bin/mktemp "$preferences.XXXXXX")"
      trap '${pkgs.coreutils}/bin/rm -f "$temporary"' EXIT
      {
        if [ -f "$preferences" ]; then
          ${pkgs.coreutils}/bin/cat "$preferences"
        else
          printf '{}\n'
        fi
      } | ${pkgs.jq}/bin/jq --slurpfile theme ${ccmuxTheme} \
        '.theme = $theme[0] | .worktree.path = ".worktrees/{name}"' > "$temporary"
      ${pkgs.coreutils}/bin/mv "$temporary" "$preferences"
    ''}
  '';

  # Use prefix+a for ccmux; keep the existing prefix+Ctrl+p binding intact.
  programs.tmux.extraConfig = ''
    bind-key a run-shell -C 'display-popup -E -w 90% -h 90% -d "#{pane_current_path}" "${pkgs.lib.getExe ccmux} --client-tty #{client_tty}"'
  '';

  home.file."${agentHomePath}/themes/stylix.json".source =
    (pkgs.formats.json { }).generate "omp-theme-stylix.json"
      theme;

  home.file."${agentHomePath}/keybindings.yml".source =
    (pkgs.formats.json { }).generate "omp-keybindings.json"
      (import ./keybindings.nix);

  home.file."${agentHomePath}/AGENTS.md".source = ./context.md;

  home.packages = [
    ccmux
    ompWrapper
    ompUnwrapped
  ];
}
