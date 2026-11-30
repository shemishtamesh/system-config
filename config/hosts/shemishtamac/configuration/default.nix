{
  shared,
  inputs,
  host,
  ...
}:
{
  imports = [
    ./services
    ./homebrew.nix
  ];

  system.primaryUser = builtins.head (builtins.attrNames host.users);

  # Enable alternative shell support in nix-darwin.
  programs.zsh.enable = true;
  # handled by home manager
  programs.zsh.enableGlobalCompInit = false;

  system = {
    defaults = {
      dock = {
        autohide = true;
        largesize = 128;
        tilesize = 16;
        magnification = true;
        show-recents = false;
      };
      finder = {
        FXPreferredViewStyle = "clmv";
        AppleShowAllExtensions = true;
        AppleShowAllFiles = true;
        FXEnableExtensionChangeWarning = false;
        FXDefaultSearchScope = "SCcf";
        ShowPathbar = true;
        ShowStatusBar = true;
      };
      NSGlobalDomain = {
        AppleICUForce24HourTime = true;
        AppleInterfaceStyle = "Dark";
        AppleShowAllExtensions = true;
      };
      magicmouse.MouseButtonMode = "TwoButton";
    };
    keyboard = {
      enableKeyMapping = true;
      userKeyMapping = [
        {
          # Caps Lock -> Escape
          HIDKeyboardModifierMappingSrc = 30064771129; # 0x700000039
          HIDKeyboardModifierMappingDst = 30064771113; # 0x700000029
        }
        {
          # Left Shift -> Fn
          HIDKeyboardModifierMappingSrc = 30064771297; # 0x7000000E1
          HIDKeyboardModifierMappingDst = 1095216660483; # 0xFF00000003
        }
        {
          # Left Command -> Left Shift
          HIDKeyboardModifierMappingSrc = 30064771299; # 0x7000000E3
          HIDKeyboardModifierMappingDst = 30064771297; # 0x7000000E1
        }
      ];
    };

    # Used for backwards compatibility, please read the changelog before changing.
    # $ darwin-rebuild changelog
    stateVersion = 6;

    # Set Git commit hash for darwin-version.
    configurationRevision = with inputs; self.rev or self.dirtyRev or null;
  };

  stylix = {
    inherit (shared.theme.stylix_settings) enable base16Scheme fonts;
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    substituters = [
      "https://nix-community.cachix.org"
    ];
    trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
    trusted-users = (builtins.attrNames host.users);
  };

  # use touch id auth for sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  # prevent `error: Build user group has mismatching GID, aborting activation`
  ids.gids.nixbld = 30000;

  # The platform the configuration will be used on.
  nixpkgs.hostPlatform = host.system;
  nixpkgs.config = shared.nixpkgs_config;
}
