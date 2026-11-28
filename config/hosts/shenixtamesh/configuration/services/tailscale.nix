{ config, pkgs, ... }:

let
  tailscaleWrapped = pkgs.symlinkJoin {
    name = "tailscale-wrapped";
    paths = [ pkgs.tailscale ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/tailscale \
        --argv0 "tailscale" \
        --run 'if [ "$1" = "up" ]; then set -- "$@" "--login-server=https://$(cat ${
          config.sops.secrets."headscale/domain".path
        })"; fi'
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

  networking.firewall.trustedInterfaces = [ "tailscale0" ];
}
