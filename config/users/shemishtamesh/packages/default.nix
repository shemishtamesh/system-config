{
  pkgs,
  stable-pkgs,
  host,
  inputs,
  ...
}:
let
  shared_modules = [
    ./documentation.nix
    # ./kitty.nix
    ./wezterm.nix
    ./git.nix
    ./zsh.nix
    ./starship.nix
    ./zoxide.nix
    ./fzf.nix
    ./atuin.nix
    ./iris.nix
    ./carapace.nix
    ./bat.nix
    ./btop.nix
    ./direnv.nix
    ./tmux
    # ./tattoy.nix
    ./nixvim.nix
    ./nix-index.nix
    ./zen-browser.nix
    ./pi-coding-agent
    ./omp
    ./nh.nix
    ./bitwarden.nix
    ./mpv.nix
    ./cliamp
  ];
  shared_packages = with pkgs; [
    ncdu
    libqalculate
    ripgrep
    fd
    eza
    tldr
    atool
    unrar
    unzip
    wget
    curl
    # glow
    rmtrash
    trash-cli
    fastfetch
    yazi
    killall
    nps
    nix-diff
    nix-output-monitor
    nvd
    nixpkgs-track
    stable-pkgs.devenv
    slack
    inputs.nixpkgs-multiverse.packages.${host.system}.mvs
  ];
  per_host = {
    shenixtamesh = {
      modules = [
        ./hyprland
        ./learnharness
        ./hypridle.nix
        ./hyprcursor.nix
        ./cliphist.nix
        ./noctalia.nix
        ./quickshell
        ./notification-log.nix
        ./easyeffects.nix
        ./transmission.nix
        ./spotify.nix
        ./protonup.nix
        ./nixcord.nix
        ./ssh.nix
        ./kdeconnect.nix
        ./zathura.nix
      ];
      packages = with pkgs; [
        cht-sh
        (stable-pkgs.bottles.override { removeWarningPopup = true; })
        audacity
        stable-pkgs.aseprite
        imv
        pulsemixer
        hyprpicker
        hyprshot
        wl-clipboard
        obs-studio
        stable-pkgs.libreoffice
        difftastic
        altus
        pavucontrol
        cliphist
        qpwgraph
        transmission_4-gtk
        stable-pkgs.solarus-quest-editor
        scrcpy
        android-tools
        visidata
        silverbullet
        drawy
      ];
    };
    shemishtamac = {
      modules = [
        ./databricks.nix
      ];
      packages = with pkgs; [
        google-cloud-sdk
        stable-pkgs.visidata
      ];
    };
  };
in
{
  # sorting to help comparing different builds
  imports = builtins.sort builtins.lessThan (
    shared_modules ++ (per_host.${host.hostname}.modules or [ ])
  );
  home.packages = builtins.sort (a: b: a.outPath < b.outPath) (
    shared_packages ++ (per_host.${host.hostname}.packages or [ ])
  );
}
