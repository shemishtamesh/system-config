{ pkgs }:
let
  version = "0.27.5";
  system = pkgs.stdenv.hostPlatform.system;
in
if
  builtins.elem system [
    "x86_64-linux"
    "aarch64-darwin"
  ]
then
  pkgs.rustPlatform.buildRustPackage {
    pname = "landstrip";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://codeload.github.com/landstrip/landstrip/tar.gz/refs/tags/${version}";
      name = "landstrip-${version}.tar.gz";
      hash = "sha256-UIuTzVBi7+jQjCS1j2Tv1402D6pa101w7D9v4tjcCa8=";
    };
    sourceRoot = "landstrip-${version}/packages/landstrip";
    cargoLock.lockFile = ./Cargo.lock;
    patches =
      pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        ./sigwinch.patch
        ./host-pid.patch
      ]
      ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        ./macos-terminal.patch
        ./macos-voice.patch
      ];
    cargoBuildFlags = [
      "--bin"
      "landstrip"
    ];
    cargoTestFlags = [ "--lib" ];
    doCheck = true;
  }
else
  throw "Unsupported landstrip platform: ${system}"
