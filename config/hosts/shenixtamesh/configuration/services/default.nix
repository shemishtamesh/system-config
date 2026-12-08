{ pkgs, ... }:
{
  imports = [
    ./web
    ./tailscale.nix
  ];

  services = {
    blueman.enable = true;
    gvfs.enable = true;
    udisks2.enable = true;
    flatpak.enable = true;
    udev.extraRules = ''
      KERNEL=="i2c-[0-9]*", GROUP="wheel", MODE="0660"
    ''; # external monitor brightness control

    displayManager.gdm.enable = true;
    desktopManager.gnome.enable = false;
    gnome = {
      core-apps.enable = true;
      core-os-services.enable = true;
      gnome-keyring.enable = true;
    };

    xserver = {
      # Enable the X11 windowing system.
      enable = true;

      xkb = {
        # Configure keymap in X11
        layout = "us";
        variant = "";
      };

      videoDrivers = [ "nvidia" ];
    };
    printing.enable = true; # Enable CUPS to print documents.
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber.enable = true;

      # use the example session manager (no others are packaged yet so this is enabled by default,
      # no need to redefine it in your config for now)
      #media-session.enable = true;
    };
    pulseaudio.enable = false;
    playerctld.enable = true;

  };
  environment.systemPackages = with pkgs; [
    pipewire.jack
  ];
}
