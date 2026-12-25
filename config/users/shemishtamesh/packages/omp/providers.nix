{ pkgs, config }:
let
  json = pkgs.formats.json { };
  keySecrets = {
    OPENROUTER_API_KEY = "openrouter/general_api_key";
    GROQ_API_KEY = "groq/general_api_key";
    NVIDIA_API_KEY = "nvidia/nim/general_api_key";
    GEMINI_API_KEY = "google/gemini/general_api_key";
    KILO_API_KEY = "kilo/general_api_key";
  };
  selectedModels = {
    ollama = [
      "ornith"
      "gpt-oss:20b"
    ];
    groq = [
      "openai/gpt-oss-120b"
      "openai/gpt-oss-20b"
      "groq/compound"
      "groq/compound-mini"
    ];
    kilo = [ "kilo-auto/free" ];
  };
  baseSettings = json.generate "omp-provider-defaults.json" {
    modelRoles.default = "ollama/ornith";
    defaultThinkingLevel = "low";
    setupVersion = 3;
    disabledProviders = [
      "opencode"
      "opencode-go"
    ];
    theme = {
      dark = "stylix";
      light = "stylix";
    };
    symbolPreset = "nerd";
    composer = {
      shape = "borderless";
      tokenRate = true;
      providerIcon = true;
    };
    statusLine.preset = "default";
    tui = {
      codeFrame = true;
      codexResetFireworks = true;
      tight = true;
      vimMode = true;
      vimModeDisplay = "icon";
    };
    display = {
      subagentLivePreview = true;
      toolActivity = "concise";
      usage.enabled = false;
    };
    doubleEscapeAction = "rewind";
    input = {
      bareExitOnEmptySession = true;
      confirmClear = "double";
      confirmInterrupt = true;
    };
    treeFilterMode = "branches";
    emojiAutocomplete = false;
    toolInterceptor.enabled = false;
    error.notify = "on";
    stt.enabled = false;
    magicKeywords.enabled = true;
    autoResume = true;
    startup = {
      quiet = true;
      checkUpdate = false;
    };
    compaction = {
      experimentalContextManagement = true;
      handoffSaveToDisk = false;
    };
    memory.backend = "mnemopi";
    edit.mode = "sloppy";
    bash = {
      allowCompoundCommands = true;
      direnv = "off";
    };
  };
in
{
  # Paths, not secret contents, enter the store. OMP's explicit /login
  # credentials retain precedence; absent SOPS keys leave native auth alone.
  shellSetup = pkgs.lib.concatStringsSep "\n" (
    pkgs.lib.mapAttrsToList (variable: secret: ''
      if omp_sops_key="$(${pkgs.coreutils}/bin/cat ${
        pkgs.lib.escapeShellArg config.sops.secrets.${secret}.path
      } 2>/dev/null)" \
        && [ -n "$omp_sops_key" ]; then
        export ${variable}="$omp_sops_key"
      fi
      unset omp_sops_key
    '') keySecrets
  );

  settings = baseSettings;

  models = json.generate "omp-provider-models.json" {
    providers = {
      ollama = {
        baseUrl = "http://localhost:11434/v1";
        api = "openai-completions";
        auth = "none";
        discovery.type = "ollama";
        models = map (id: {
          inherit id;
          reasoning = true;
        }) selectedModels.ollama;
      };
      groq = {
        baseUrl = "https://api.groq.com/openai/v1";
        api = "openai-completions";
        modelOverrides = pkgs.lib.genAttrs selectedModels.groq (_: {
          reasoning = true;
        });
      };
      kilo = {
        baseUrl = "https://api.kilo.ai/api/gateway";
        api = "openai-completions";
        compat.thinkingFormat = "openrouter";
        modelOverrides = pkgs.lib.genAttrs selectedModels.kilo (_: {
          reasoning = true;
        });
      };
      openrouter.baseUrl = "https://openrouter.ai/api/v1";
      nvidia.baseUrl = "https://integrate.api.nvidia.com/v1";
    };
  };

  secretDeclarations = pkgs.lib.mapAttrs' (_: secret: pkgs.lib.nameValuePair secret { }) keySecrets;
}
