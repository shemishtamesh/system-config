import { readFileSync, writeFileSync } from "node:fs";

function replaceOnce(source: string, before: string, after: string): string {
  const index = source.indexOf(before);
  if (index < 0 || source.indexOf(before, index + before.length) !== -1) {
    throw new Error(`Upstream OMP extension changed: expected one ${JSON.stringify(before)}`);
  }
  return source.slice(0, index) + after + source.slice(index + before.length);
}

export function renderOmpExtension(
  source: string,
  markersDir: string,
  version: string,
): string {
  source = replaceOnce(
    source,
    '  const AGENT_TYPE = "omp";',
    String.raw`  const AGENT_TYPE = "omp";
  // Landstrip forwards the payload's host PID across its PID namespace.
  // Keep process.pid for temporary filenames; only the daemon-facing PID changes.
  const hostPidText = process.env.LANDSTRIP_HOST_PID ?? "";
  const hostPid = Number(hostPidText);
  const markerPid =
    Number.isSafeInteger(hostPid) && hostPid > 0 && String(hostPid) === hostPidText
      ? hostPid
      : process.pid;`,
  );
  source = replaceOnce(source, "      pid: process.pid,", "      pid: markerPid,");
  source = source
    .replaceAll('"__CCMUX_MARKERS_DIR__"', JSON.stringify(markersDir))
    .replaceAll('"__CCMUX_VERSION__"', JSON.stringify(version))
    .replaceAll("__CCMUX_VERSION__", version);

  // Launchers refresh a writable copy before OMP starts, like its settings.
  return source;
}

if (import.meta.main) {
  const [sourcePath, outputPath, markersDir, version] = process.argv.slice(2);
  writeFileSync(
    outputPath,
    renderOmpExtension(readFileSync(sourcePath, "utf8"), markersDir, version),
  );
}
