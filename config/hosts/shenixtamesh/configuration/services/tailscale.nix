{ config, pkgs, ... }:

let
  tailscaleWrapped = pkgs.symlinkJoin {
    name = "tailscale-wrapped";
    paths = [ pkgs.tailscale ];
    postBuild = ''
      rm $out/bin/tailscale
      cat > $out/bin/tailscale <<'EOF'
      #!${pkgs.runtimeShell}
      if [ "$1" = "up" ]; then
        DOMAIN=$(cat ${config.sops.secrets."headscale/domain".path})
        exec ${pkgs.tailscale}/bin/tailscale "$@" "--login-server=https://$DOMAIN"
      fi
      exec ${pkgs.tailscale}/bin/tailscale "$@"
      EOF
      chmod +x $out/bin/tailscale
    '';
  };
in
{
  sops.secrets = {
    "headscale/key" = { };
    "headscale/domain" = { };
  };

  services.tailscale = {
    enable = true;
    package = tailscaleWrapped;
    openFirewall = true;
    authKeyFile = config.sops.secrets."headscale/key".path;
  };

  systemd.services.tailscaled-autoconnect = {
    after = [ "sops-install-secrets.service" ];
    wants = [ "sops-install-secrets.service" ];
  };

  networking.firewall.trustedInterfaces = [ "tailscale0" ];
}
