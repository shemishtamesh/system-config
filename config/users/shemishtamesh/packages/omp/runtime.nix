{ config, pkgs }:
let
  temporaryDirectory =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/.cache/omp-tmp"
    else
      "/tmp/omp-agent";
in
{
  inherit temporaryDirectory;

  shellSetup = ''
    omp_tmp_base=${pkgs.lib.escapeShellArg temporaryDirectory}
    ${pkgs.coreutils}/bin/mkdir -p "$omp_tmp_base" || exit 1
    TMPDIR="$(${pkgs.coreutils}/bin/mktemp -d "$omp_tmp_base/session.XXXXXX")" || exit 1
    export TMPDIR
    export TMP="$TMPDIR"
    export TEMP="$TMPDIR"

    export XDG_CACHE_HOME="$TMP/cache"
    export NIX_CACHE_HOME="$XDG_CACHE_HOME/nix"
    export UV_CACHE_DIR="$XDG_CACHE_HOME/uv"
    export TYPST_PACKAGE_CACHE_PATH="$XDG_CACHE_HOME/typst/packages"
    export GOMODCACHE="$TMP/go/pkg/mod"
    export GOCACHE="$XDG_CACHE_HOME/go-build"
    export GH_CONFIG_DIR="$TMP/gh"
    ${pkgs.coreutils}/bin/mkdir -p "$XDG_CACHE_HOME" "$NIX_CACHE_HOME" \
      "$UV_CACHE_DIR" "$TYPST_PACKAGE_CACHE_PATH" "$GOMODCACHE" "$GOCACHE" \
      "$GH_CONFIG_DIR" || exit 1

    ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      omp_nix_conf_dir="$(${pkgs.coreutils}/bin/realpath -e /etc/static/nix)" || exit 1
      export NIX_CONF_DIR="$omp_nix_conf_dir"
    ''}
    export NIX_SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
    export SSL_CERT_FILE="$NIX_SSL_CERT_FILE"
  '';
}
