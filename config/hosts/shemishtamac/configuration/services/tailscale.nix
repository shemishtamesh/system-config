{ config, pkgs, ... }:

let
  tailscaleWrapped = pkgs.symlinkJoin {
    name = "tailscale-wrapped";
    paths = [ pkgs.tailscale ];
    postBuild = ''
      rm $out/bin/tailscale
      cat > $out/bin/tailscale <<EOF
      #!${pkgs.runtimeShell}
      if [ "\$1" = "up" ]; then
        DOMAIN=\$(cat ${config.sops.secrets."headscale/domain".path})
        exec ${pkgs.tailscale}/bin/tailscale "\$@" \
          "--login-server=https://\$DOMAIN" \
          "--auth-key=file:${config.sops.secrets."headscale/key".path}"
      fi
      exec ${pkgs.tailscale}/bin/tailscale "\$@"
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
  };

  launchd.daemons.tailscale-autoconnect = {
    script = ''
      # Wait for tailscaled daemon socket (exit 0 = Running, exit 1 = Logged out/Stopped)
      until ${tailscaleWrapped}/bin/tailscale status >/dev/null 2>&1 || [ $? -eq 1 ]; do
        sleep 1
      done

      # Wait for sops-nix to decrypt the Headscale secrets
      until [ -s "${config.sops.secrets."headscale/domain".path}" ] && [ -s "${
        config.sops.secrets."headscale/key".path
      }" ]; do
        sleep 1
      done

      state=$(${tailscaleWrapped}/bin/tailscale status --json | ${pkgs.jq}/bin/jq -r .BackendState)
      if [ "$state" != "Running" ]; then
        ${tailscaleWrapped}/bin/tailscale up
      fi
    '';
    serviceConfig = {
      Label = "com.tailscale.autoconnect";
      RunAtLoad = true;
      KeepAlive = {
        SuccessfulExit = false;
      };
      StandardOutPath = "/var/log/tailscale-autoconnect.log";
      StandardErrorPath = "/var/log/tailscale-autoconnect.log";
    };
  };
}
