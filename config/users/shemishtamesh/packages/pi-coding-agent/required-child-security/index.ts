import { getAgentDir, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { createRequire } from "node:module";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

function failClosed(): never {
  // Pi catches extension errors and continues, so throwing would fail open.
  process.stderr.write("[required-child-security] Cannot require child permissions; exiting.\n");
  process.exit(1);
}

export default async function requiredChildSecurity(pi: ExtensionAPI) {
  try {
    // Resolve from Pi's managed npm directory, even when this extension lives in Nix.
    const npmDir = join(getAgentDir(), "npm");
    const requireInstalled = createRequire(join(npmDir, "package.json"));
    const { registerRequiredChildExtensions } = await import(
      pathToFileURL(requireInstalled.resolve("pi-subagents/required-child-extensions")).href
    );
    // Extension entrypoint for the pinned permission package, not its service export.
    const permissionPath = join(npmDir, "node_modules/@gotgenes/pi-permission-system/src/index.ts");
    let registration: { dispose(): void } | undefined;

    // Load this extension before pi-subagents so registration precedes its startup hooks.
    pi.on("session_start", (_event, ctx) => {
      try {
        registration?.dispose();
        registration = registerRequiredChildExtensions({
          sessionId: ctx.sessionManager.getSessionId(),
          extensions: [{ id: "pi-permission-system", path: permissionPath }],
          requireForAllRunners: true,
        });
      } catch {
        failClosed();
      }
    });
    pi.on("session_shutdown", () => {
      registration?.dispose();
      registration = undefined;
    });
  } catch {
    failClosed();
  }
}
