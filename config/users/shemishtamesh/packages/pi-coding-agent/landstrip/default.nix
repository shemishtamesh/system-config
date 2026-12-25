{ pkgs }:
let
  version = "0.27.5";
  platform =
    {
      "x86_64-linux" = {
        npmPlatform = "linux-x64";
        hash = "sha512-UuZjqU1Fi3j62ZqTtIrDgmSJccHPiym9VVAz/XNYPDwmcv1jqfbd65Sa28D7NtIA/DoSYt+UZeSbBe1JiU4vzA==";
      };
      "aarch64-darwin" = {
        npmPlatform = "darwin-arm64";
        hash = "sha512-VmUMRK5VjFkzT7MaedJXHE6NZnUYEKK4EHHb8djIhpx0Jh8roG6ObwwpQtT511cb5r0kaTyOjzo5H8fB5hdVVQ==";
      };
    }
    .${pkgs.stdenv.hostPlatform.system}
      or (throw "Unsupported landstrip platform: ${pkgs.stdenv.hostPlatform.system}");
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "landstrip";
  inherit version;
  src = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@landstrip/landstrip-${platform.npmPlatform}/-/landstrip-${platform.npmPlatform}-${version}.tgz";
    inherit (platform) hash;
  };
  sourceRoot = "package";
  nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];
  buildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.stdenv.cc.cc.lib ];
  # Replace the Linux AppImage with its binaries; no runtime FUSE required.
  postPatch = pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
    ./bin/landstrip --appimage-extract > /dev/null
    cp squashfs-root/usr/bin/* bin/
  '';
  installPhase = ''
    runHook preInstall
    install -Dm755 -t "$out/bin" bin/*
    runHook postInstall
  '';
}
