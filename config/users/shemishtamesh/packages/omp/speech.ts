import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";
import { findScopedSettings } from "@oh-my-pi/pi-coding-agent/config/settings";
import { cfgSpeechEnabled } from "@oh-my-pi/pi-coding-agent/tts/settings";
import { vocalizer } from "@oh-my-pi/pi-coding-agent/tts/vocalizer";

export default function speech(pi: ExtensionAPI): void {
  function toggle(args: string, ctx: ExtensionContext): void {
    const action = args.trim().toLowerCase();
    if (action !== "" && action !== "on" && action !== "off") {
      ctx.ui.notify("Usage: /tts [on|off]", "warning");
      return;
    }

    const settings = findScopedSettings(ctx.cwd)!;
    const enabled = action === "" ? !cfgSpeechEnabled.get(settings) : action === "on";
    // Session-only: never rewrite the Nix-managed configuration.
    cfgSpeechEnabled.override(settings, enabled);
    if (!enabled) vocalizer.clear();
    ctx.ui.notify(`Reply speech ${enabled ? "on" : "off"}`, "info");
  }

  pi.registerCommand("tts", {
    description: "Toggle spoken replies (/tts on|off)",
    handler: async (args, ctx) => toggle(args, ctx),
  });
  pi.registerShortcut("ctrl+alt+s", {
    description: "Toggle spoken replies",
    handler: ctx => toggle("", ctx),
  });
}
