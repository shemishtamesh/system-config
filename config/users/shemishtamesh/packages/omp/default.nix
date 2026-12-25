{ config, pkgs, ... }:
let
  providers = import ./providers.nix { inherit config pkgs; };
  theme = import ./theme.nix { palette = config.lib.stylix.colors.withHashtag; };
  # Like Pi's writable speak.json: refresh from Nix before each launch.
  # install replaces old symlinks without writing through to the store.
  configShellSetup = ''
    ${pkgs.coreutils}/bin/install -Dm600 ${providers.settings} \
      ${pkgs.lib.escapeShellArg "${config.home.homeDirectory}/.omp/agent/config.yml"} || exit 1
    ${pkgs.coreutils}/bin/install -Dm600 ${providers.models} \
      ${pkgs.lib.escapeShellArg "${config.home.homeDirectory}/.omp/agent/models.yml"} || exit 1
  '';
  permissions = import ./permissions.nix {
    inherit config pkgs configShellSetup;
    providerShellSetup = providers.shellSetup;
  };
in
{
  sops.secrets = providers.secretDeclarations;

  home.file.".omp/agent/themes/stylix.json".source =
    (pkgs.formats.json { }).generate "omp-theme-stylix.json"
      theme;

  home.file.".omp/agent/keybindings.yml".text = ''
    tui.select.up: [up, ctrl+p]
    tui.select.down: [down, ctrl+n]
  '';

  home.packages = [
    permissions.ompWrapper
    (pkgs.writeShellScriptBin "omp-unwrapped" ''
      export PATH="${pkgs.lib.makeBinPath [ pkgs.python3 ]}:$PATH"
      ${configShellSetup}
      exec ${pkgs.omp}/bin/omp "$@"
    '')
  ];
}
