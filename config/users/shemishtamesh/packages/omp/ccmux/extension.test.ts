import { afterEach, describe, expect, it } from "bun:test";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";
import { renderOmpExtension } from "./render-extension";

if (!process.env.CCMUX_OMP_SOURCE) {
  throw new Error("Set CCMUX_OMP_SOURCE to the pinned upstream src/plugins/omp/ccmux.js");
}
const source = readFileSync(process.env.CCMUX_OMP_SOURCE, "utf8");
const roots: string[] = [];
afterEach(() => {
  for (const root of roots.splice(0)) rmSync(root, { recursive: true, force: true });
});

async function startExtension(hostPid?: string) {
  const root = mkdtempSync(join(tmpdir(), "ccmux-omp-test-"));
  roots.push(root);
  const markersDir = join(root, 'markers with "quotes" and \\backslashes');
  const extensionPath = join(root, "ccmux.mjs");
  writeFileSync(extensionPath, renderOmpExtension(source, markersDir, "1.4.8"));

  // Each distinct module creates its default extension while this environment
  // is set. Restore it before returning so no other test inherits the fixture.
  const previousPid = process.env.LANDSTRIP_HOST_PID;
  let extension: (api: { on: (name: string, handler: Handler) => void }) => void;
  try {
    if (hostPid === undefined) delete process.env.LANDSTRIP_HOST_PID;
    else process.env.LANDSTRIP_HOST_PID = hostPid;
    extension = (await import(pathToFileURL(extensionPath).href)).default;
  } finally {
    if (previousPid === undefined) delete process.env.LANDSTRIP_HOST_PID;
    else process.env.LANDSTRIP_HOST_PID = previousPid;
  }

  let sessionId = "S1";
  const timers = new Map<number, () => unknown>();
  let nextTimer = 0;
  const ctx = {
    cwd: "/repo",
    agent: { kind: "main" },
    sessionManager: {
      getSessionId: () => sessionId,
      getSessionFile: () => `/sessions/${sessionId}.jsonl`,
    },
    isIdle: () => true,
    setInterval: (callback: () => unknown) => {
      const id = nextTimer++;
      timers.set(id, callback);
      return id;
    },
    clearTimer: (id: number) => { timers.delete(id); },
  };
  type Handler = (event: Record<string, unknown>, context: typeof ctx) => unknown;
  const handlers = new Map<string, Handler>();
  extension({ on: (name, handler) => { handlers.set(name, handler); } });
  return {
    ctx,
    async fire(name: string, event: Record<string, unknown> = {}, context = ctx) {
      const handler = handlers.get(name);
      if (!handler) throw new Error(`No handler for ${name}`);
      await handler(event, context);
    },
    marker(id = sessionId) {
      return JSON.parse(readFileSync(join(markersDir, `omp-${id}.json`), "utf8"));
    },
    files: () => readdirSync(markersDir).sort(),
    switchTo(id: string) { sessionId = id; },
    async tick() {
      for (const callback of [...timers.values()]) await callback();
    },
  };
}

describe("Landstrip PID forwarding", () => {
  it.each(["1", "424242", "9007199254740991"])("uses positive safe host PID %s", async (pid) => {
    const harness = await startExtension(pid);
    await harness.fire("session_start");
    expect(harness.marker()).toMatchObject({ pid: Number(pid), agent_type: "omp", session_id: "S1" });
    await harness.fire("session_shutdown");
    expect(harness.files()).toEqual([]);
  });

  it.each([
    undefined, "", "0", "-1", "1.5", "1e3", "+42", " 42", "42\n", "0042",
    "NaN", "Infinity", "42junk", "9007199254740992", "9007199254740993",
  ])("falls back for absent or invalid host PID %p", async (pid) => {
    const harness = await startExtension(pid);
    await harness.fire("session_start");
    expect(harness.marker().pid).toBe(process.pid);
    await harness.fire("agent_start");
    expect(harness.marker()).toMatchObject({ pid: process.pid, state: "working" });
    await harness.fire("session_shutdown");
    expect(harness.files()).toEqual([]);
  });
});

describe("patched upstream marker lifecycle", () => {
  it("preserves identity, prompts, approval FIFO, compaction, retry, and reconciliation", async () => {
    const harness = await startExtension("424242");
    await harness.fire("session_start");
    expect(harness.marker()).toMatchObject({
      pid: 424242, state: "idle", directory: "/repo", transcript_path: "/sessions/S1.jsonl",
    });
    await harness.fire("before_agent_start", { prompt: "  fix the bug  " });
    await harness.fire("agent_start");
    expect(harness.marker()).toMatchObject({ pid: 424242, state: "working", last_prompt: "fix the bug" });
    await harness.fire("tool_approval_requested", { toolCallId: "one", toolName: "bash" });
    await harness.fire("tool_approval_requested", { toolCallId: "two", toolName: "edit" });
    expect(harness.marker()).toMatchObject({ state: "waiting_permission", pending_tool: "bash" });
    await harness.fire("tool_approval_resolved", { toolCallId: "one" });
    expect(harness.marker()).toMatchObject({ state: "waiting_permission", pending_tool: "edit" });
    await harness.fire("tool_approval_resolved", { toolCallId: "two" });
    expect(harness.marker()).toMatchObject({ pid: 424242, state: "working" });
    expect(harness.marker().pending_tool).toBeUndefined();
    await harness.tick();
    expect(harness.marker().state).toBe("idle");
    await harness.fire("auto_compaction_start");
    await harness.fire("auto_retry_start");
    await harness.fire("auto_compaction_end");
    expect(harness.marker().state).toBe("working");
    await harness.fire("auto_retry_end");
    expect(harness.marker()).toMatchObject({ pid: 424242, state: "idle", last_prompt: "fix the bug" });
    await harness.fire("session_shutdown");
    await harness.tick();
    expect(harness.files()).toEqual([]);
  });

  it.each(["session_switch", "session_branch", "session_fork"])("rebinds without leaking markers on %s", async (event) => {
    const harness = await startExtension("424242");
    await harness.fire("session_start");
    await harness.fire("agent_start");
    await harness.fire("tool_approval_requested", { toolCallId: "old", toolName: "bash" });
    harness.switchTo("S2");
    await harness.fire(event);
    await harness.tick();
    expect(harness.files()).toEqual(["omp-S2.json"]);
    expect(harness.marker()).toMatchObject({
      pid: 424242, session_id: "S2", state: "idle", transcript_path: "/sessions/S2.jsonl",
    });
    expect(harness.marker().pending_tool).toBeUndefined();
    await harness.fire("tool_approval_resolved", { toolCallId: "old" });
    expect(harness.marker().state).toBe("idle");
    await harness.fire("session_shutdown");
    await harness.tick();
    expect(harness.files()).toEqual([]);
  });

  it("ignores subagent events without replacing or deleting the main marker", async () => {
    const harness = await startExtension("424242");
    await harness.fire("session_start");
    const original = harness.marker();
    const sub = { ...harness.ctx, agent: { kind: "sub" } };
    for (const event of ["session_start", "agent_start", "tool_approval_requested", "session_switch", "session_shutdown"]) {
      await harness.fire(event, { toolCallId: "sub", toolName: "bash" }, sub);
    }
    expect(harness.files()).toEqual(["omp-S1.json"]);
    expect(harness.marker()).toEqual(original);
    await harness.fire("session_shutdown");
    expect(harness.files()).toEqual([]);
  });
});
