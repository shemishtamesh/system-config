{
  config,
  pkgs,
  agentDirectory,
  temporaryDirectory,
  ccmuxMarkersDir,
}:
let
  jsonFormat = pkgs.formats.json { };

  secretFiles = [
    "**/.env"
    "**/.env.*"
    "**/.envrc"
    "**/*.pem"
    "**/*.key"
    "**/.netrc"
    "**/.npmrc"
    "**/.pypirc"
    "**/.git-credentials"
    "**/auth.json"
    "**/auth.yaml"
    "**/auth.yml"
    "**/auth.toml"
    "**/auth.ini"
    "**/auth.conf"
    "**/auth.env"
  ];

  absoluteReadDenyDirectories =
    if pkgs.stdenv.hostPlatform.isDarwin then
      [
        "/private/etc"
        "/private/var"
        "/private/tmp"
        "/Users"
        "/System"
        "/Library"
        "/var/root"
        "/cores"
        "/Volumes"
      ]
    else
      [
        "/home"
        "/root"
        "/etc"
        "/run"
        "/var"
        "/var/tmp"
        "/tmp"
        "/proc"
        "/sys"
        "/mnt"
        "/media"
        "/boot"
      ];

  devicePaths = [
    "/dev/null"
    "/dev/urandom"
    "/dev/random"
    "/dev/zero"
  ];

  # OMP stores settings, credentials, and sessions in SQLite databases here.
  # Keep secret-file globs intact: no blanket auth-file exception is needed.
  ompPaths = [
    (builtins.dirOf agentDirectory)
    ccmuxMarkersDir
  ]
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    "${config.xdg.dataHome}/omp"
    "${config.xdg.stateHome}/omp"
    "${config.xdg.cacheHome}/omp"
  ];

  # Protect global/project configuration, not OMP's writable session and cache databases.
  ompConfigNames = [
    "config.yml"
    "config.yaml"
    "models.yml"
    "models.yaml"
    "keybindings.yml"
    "keybindings.yaml"
    "keybindings.json"
    "AGENTS.md"
    "SYSTEM.md"
    "APPEND_SYSTEM.md"
    "extensions"
    "themes"
    "agents"
    "skills"
    "prompts"
  ];
  ompConfigPaths = pkgs.lib.concatMap (directory: map (name: "${directory}/${name}") ompConfigNames) [
    agentDirectory
    "./.omp"
  ];

  sharedReadWritePaths = [
    "."
    "/tmp/nvim.${config.home.username}"
    temporaryDirectory
  ];

  readOnlyPaths = [
    "/nix/store"
    "/run/current-system"
    "~/.nix-profile"
    "~/.local/state/nix"
    "~/.config/git/ignore"
    "~/.config/git/config"
    "~/.cache/fontconfig/"
    "/etc/passwd"
    "/etc/resolv.conf"
    "/etc/nix/registry.json"
    "/proc/stat"
    "/proc/cpuinfo"
    "/sys/devices/system/cpu"
    "/sys/kernel/mm/transparent_hugepage/enabled"
    "../../.git" # for worktrees at .worktrees/branch
    "~/.databrickscfg"
  ]
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    # /tmp resolves here on macOS; allow only explicit host-side image pastes.
    "/private/tmp/pasted-images"
    # Native addons load Apple frameworks lazily. Keep this read-only and
    # scoped to framework directories rather than allowing all of /System.
    "/System/Library/Frameworks"
    "/System/Library/PrivateFrameworks"
    "/System/Library/SubFrameworks"
    # CoreAudio loads its output component lazily when starting playback.
    "/System/Library/Components/CoreAudio.component"
    # Allow discovery/loading of the system spell-check service bundle only.
    "/System/Library/Services/AppleSpell.service"
  ]
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    # Explicit host-side tmux image pastes; no compositor access.
    "/tmp/pasted-images"
    "/proc/sys/vm/overcommit_memory"
    "/run/user/[0-9]*/pulse/native"
    # Landstrip checks both resolved and lexical paths for Bun's maps read.
    # Keep "self" as a runtime glob instead of resolving it at policy load.
    "/proc/[0-9]*/maps"
    "/proc/sel[f]/maps"
    # SQLite's OFD lock shim inspects descriptors before opening databases.
    # Reopened descriptors still resolve to targets checked by the file policy.
    "/proc/[0-9]*/fd"
    "/proc/sel[f]/fd"
    "/proc/[0-9]*/fdinfo"
    "/proc/sel[f]/fdinfo"
  ];

  landstripPolicy = jsonFormat.generate "omp-landstrip-policy.json" {
    # The Landstrip patch allows only inherited-terminal TUI ioctls.
    # New PTYs stay blocked; the sandboxed launcher sets PI_NO_PTY=1.
    macos.allowPty = false;
    macos.allowMachLookup = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      "com.apple.audio.AudioComponentRegistrar"
      "com.apple.audio.audiohald"
      "com.apple.audio.coreaudiod"
      "com.apple.tccd"
      "com.apple.tccd.system"
      # NSSpellChecker's multilingual AppleSpell XPC service.
      "mul-xpc (Apple)_OpenStep"
    ];
    network = {
      allowNetwork = true;
      allowLocalBinding = false;
      allowUnixSockets = [
        "/nix/var/nix/daemon-socket/socket"
        "${config.home.homeDirectory}/.omp/run/daemon/daemon.sock"
      ]
      ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        # macOS getaddrinfo uses the system DNS resolver's Unix socket.
        "/private/var/run/mDNSResponder"
      ]
      ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        "/run/user/[0-9]*/pulse/native"
      ];
    };
    filesystem = {
      denyRead = absoluteReadDenyDirectories;
      denyReadAlways = secretFiles;
      denyWriteAlways = secretFiles ++ ompConfigPaths;
      allowRead = sharedReadWritePaths ++ readOnlyPaths ++ devicePaths ++ ompPaths;
      allowWrite =
        sharedReadWritePaths
        ++ devicePaths
        ++ ompPaths
        ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
          # OMP duplicates its output descriptors for native-log capture.
          # Do not grant other /dev/fd entries or terminal-device opens.
          "/dev/fd/1"
          "/dev/fd/2"
        ];
    };
  };
in
{
  inherit landstripPolicy;

  # Same-user PulseAudio access works without reading its authentication cookie.
  stderrFilter = ''^\{"kind":"filesystem","code":"FILESYSTEM_DENIED".*"path":"(/proc/[0-9]+/cgroup|/sys/kernel/mm/transparent_hugepage/hpage_pmd_size)"|^Failed to load cookie file from cookie: Permission denied$'';

  scrubEnvironment = ''
    for name in $(${pkgs.coreutils}/bin/env | ${pkgs.coreutils}/bin/cut -d= -f1); do
      normalizedName="''${name,,}"
      case "$normalizedName" in
        *key*|*token*|*api*|*secret*|*credential*|*password*|\
        *auth*|*bearer*|*jwt*|*private*|*passphrase*|*cookie*|\
        *session*|*signing*|\
        ssh_agent_pid|gpg_agent_info|aws_profile|azure_config_dir|\
        google_cloud_project|kubeconfig|docker_config|netrc)
          unset "$name"
          ;;
      esac
    done
  '';
}
