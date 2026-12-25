{
  config,
  pkgs,
  providerShellSetup ? "",
  configShellSetup ? "",
}:
let
  landstrip = import ./landstrip { inherit pkgs; };
  jsonFormat = pkgs.formats.json { };

  # Deliberately duplicated from Pi so the two configurations can evolve separately.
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

  temporaryPaths =
    if pkgs.stdenv.hostPlatform.isDarwin then [ "~/.cache/omp-tmp" ] else [ "/tmp/omp-agent" ];

  # OMP stores settings, credentials, and sessions in SQLite databases here.
  # Keep secret-file globs intact: no blanket auth-file exception is needed.
  ompPaths = [
    "~/.omp"
  ]
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    "${config.xdg.dataHome}/omp"
    "${config.xdg.stateHome}/omp"
    "${config.xdg.cacheHome}/omp"
  ];

  sharedReadWritePaths = [
    "."
    "/tmp/nvim.${config.home.username}"
  ]
  ++ temporaryPaths;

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
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    "/proc/sys/vm/overcommit_memory"
    "/run/user/[0-9]*/pulse/native"
    # Landstrip checks both resolved and lexical paths for Bun's maps read.
    # Keep "self" as a runtime glob instead of resolving it at policy load.
    "/proc/[0-9]*/maps"
    "/proc/sel[f]/maps"
  ];

  landstripPolicy = jsonFormat.generate "omp-landstrip-policy.json" {
    macos.allowMachLookup = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      "com.apple.audio.AudioComponentRegistrar"
      "com.apple.audio.audiohald"
      "com.apple.audio.coreaudiod"
      "com.apple.tccd"
      "com.apple.tccd.system"
    ];
    network = {
      allowNetwork = true;
      allowLocalBinding = false;
      allowUnixSockets = [
        "/nix/var/nix/daemon-socket/socket"
        "${config.home.homeDirectory}/.omp/run/daemon/daemon.sock"
      ]
      ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        "/run/user/[0-9]*/pulse/native"
      ];
    };
    filesystem = {
      denyRead = absoluteReadDenyDirectories;
      denyReadAlways = secretFiles;
      denyWriteAlways = secretFiles ++ [
        "~/.pi"
        "./.pi"
      ];
      allowRead = sharedReadWritePaths ++ readOnlyPaths ++ devicePaths ++ ompPaths;
      allowWrite = sharedReadWritePaths ++ devicePaths ++ ompPaths;
    };
  };

  expandHome = path: pkgs.lib.replaceStrings [ "~" ] [ config.home.homeDirectory ] path;
  # Same-user PulseAudio access works without reading its authentication cookie.
  landstripNoisePattern = ''^\{"kind":"filesystem","code":"FILESYSTEM_DENIED".*"path":"(/proc/[0-9]+/cgroup|/sys/kernel/mm/transparent_hugepage/hpage_pmd_size)"|^Failed to load cookie file from cookie: Permission denied$'';
in
{
  ompWrapper = pkgs.writeShellScriptBin "omp" ''
    export PATH="${pkgs.lib.makeBinPath [ pkgs.python3 ]}:$PATH"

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

    # Reintroduce only configured provider keys after the credential scrub.
    # OMP and its child tools inherit these standard provider variables.
    ${providerShellSetup}

    ${configShellSetup}

    ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      export PULSE_SERVER="unix:''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}/pulse/native"
    ''}

    export TMPDIR=${pkgs.lib.escapeShellArg (expandHome (builtins.head temporaryPaths))}
    export TMP="$TMPDIR"
    export TEMP="$TMPDIR"
    ${pkgs.coreutils}/bin/mkdir -p "$TMPDIR" || exit 1

    ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      omp_nix_conf_dir="$(${pkgs.coreutils}/bin/realpath -e /etc/static/nix)" || exit 1
      export NIX_CONF_DIR="$omp_nix_conf_dir"
    ''}
    export NIX_SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
    export SSL_CERT_FILE="$NIX_SSL_CERT_FILE"

    exec ${landstrip}/bin/landstrip run --shield ${
      if pkgs.stdenv.hostPlatform.isDarwin then "seatbelt" else "container"
    } -p ${landstripPolicy} -- \
      ${pkgs.omp}/bin/omp "$@" \
      2> >(${pkgs.gnugrep}/bin/grep --text --line-buffered -Ev ${pkgs.lib.escapeShellArg landstripNoisePattern})
  '';
}
