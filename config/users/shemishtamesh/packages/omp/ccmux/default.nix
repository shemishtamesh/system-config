{ pkgs }:
let
  inherit (pkgs) lib;
  version = "1.4.8";
  platform =
    {
      x86_64-linux = {
        asset = "ccmux-linux-x64";
        hash = "sha256-/ow2qU40dqsrHBhS5XuG8kDsztuHT7V1Vr/nDX53W2g=";
      };
      aarch64-darwin = {
        asset = "ccmux-macos-arm64";
        hash = "sha256-4mrAWy5Jl5b40w+VZF64cqFlXuuGya7m1V5q6tRyAg4=";
      };
    }
    .${pkgs.stdenv.hostPlatform.system}
      or (throw "Unsupported ccmux platform: ${pkgs.stdenv.hostPlatform.system}");
  ompExtensionSource = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/epilande/ccmux/v${version}/src/plugins/omp/ccmux.js";
    hash = "sha256-mF6eTwnKD3w/Y0XTuHIFTKoxF8wu3I48IXUYmlIBlMY=";
  };
  mkOmpExtension =
    { markersDir }:
    assert lib.hasPrefix "/" markersDir;
    pkgs.runCommand "ccmux-omp-extension-${version}.js"
      {
        nativeBuildInputs = [ pkgs.bun ];
      }
      ''
        bun ${./render-extension.ts} ${ompExtensionSource} "$out" \
          ${lib.escapeShellArg markersDir} ${lib.escapeShellArg version}
      '';
  runtimeTools = [
    pkgs.tmux
    pkgs.git
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.procps ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ pkgs.lsof ];
  # Both the Bun executable and its embedded glibc libopentui need only glibc.
  # The embedded library is extracted at runtime, outside autoPatchelf's reach.
  runtimeLibraries = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.glibc ];
  wrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath runtimeTools)
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    (lib.makeLibraryPath runtimeLibraries)
  ];
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "ccmux";
  inherit version;
  src = pkgs.fetchurl {
    url = "https://github.com/epilande/ccmux/releases/download/v${version}/${platform.asset}";
    inherit (platform) hash;
  };
  dontUnpack = true;
  # Bun stores its bundled JavaScript and native libraries inside the executable.
  dontStrip = true;
  nativeBuildInputs = [
    pkgs.makeWrapper
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.patchelf ];
  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/libexec/ccmux"
    ${lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      patchelf --set-interpreter ${lib.escapeShellArg pkgs.stdenv.cc.bintools.dynamicLinker} \
        --set-rpath ${lib.escapeShellArg (lib.makeLibraryPath runtimeLibraries)} "$out/libexec/ccmux"
    ''}
    makeWrapper "$out/libexec/ccmux" "$out/bin/ccmux" ${lib.escapeShellArgs wrapperArgs}
    runHook postInstall
  '';
  passthru = {
    inherit mkOmpExtension;
    tests.ompExtension =
      pkgs.runCommand "ccmux-omp-extension-tests-${version}"
        {
          nativeBuildInputs = [ pkgs.bun ];
          CCMUX_OMP_SOURCE = ompExtensionSource;
        }
        ''
          cp ${./render-extension.ts} render-extension.ts
          cp ${./extension.test.ts} extension.test.ts
          bun test ./extension.test.ts
          touch "$out"
        '';
  };
  meta = {
    description = "Track AI coding agents across tmux sessions";
    homepage = "https://github.com/epilande/ccmux";
    license = lib.licenses.mit;
    mainProgram = "ccmux";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
