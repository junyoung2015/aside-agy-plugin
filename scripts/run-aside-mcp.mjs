#!/usr/bin/env node
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const isWin = process.platform === "win32";

function isExecutableFile(filePath) {
  if (!filePath) return false;
  try {
    const stat = fs.statSync(filePath);
    if (!stat.isFile()) return false;
    if (!isWin) fs.accessSync(filePath, fs.constants.X_OK);
    return true;
  } catch {
    return false;
  }
}

function findInPath(binNames) {
  const rawPath = process.env.PATH || process.env.Path || "";
  if (!rawPath) return null;
  const dirs = rawPath
    .split(path.delimiter)
    .map((dir) => dir.trim().replace(/^"(.*)"$/, "$1"))
    .filter(Boolean);

  for (const binName of binNames) {
    for (const dir of dirs) {
      const candidate = path.join(dir, binName);
      if (isExecutableFile(candidate)) return candidate;
    }
  }
  return null;
}

function resolveAsideBinary() {
  const explicitAsideBin = (process.env.ASIDE_BIN ?? "").trim();
  if (explicitAsideBin) {
    if (isExecutableFile(explicitAsideBin)) {
      return explicitAsideBin;
    }
    process.stderr.write(
      `Error: ASIDE_BIN='${explicitAsideBin}' is not an executable file.\n`
    );
    process.exit(1);
  }

  const candidates = [];

  const fromPath = findInPath(isWin ? ["aside.exe", "aside"] : ["aside"]);
  if (fromPath) {
    candidates.push(fromPath);
  }

  const home = os.homedir();
  if (isWin) {
    if (process.env.ASIDE_CLI_INSTALL_DIR) {
      candidates.push(path.join(process.env.ASIDE_CLI_INSTALL_DIR, "current", "aside.exe"));
    }
    const localAppData = process.env.LOCALAPPDATA || path.join(home, "AppData", "Local");
    candidates.push(
      path.join(localAppData, "Aside", "CLI", "current", "aside.exe"),
      path.join(home, ".local", "bin", "aside.exe")
    );
  } else {
    candidates.push(
      path.join(home, ".local", "bin", "aside"),
      "/opt/homebrew/bin/aside",
      "/usr/local/bin/aside"
    );
  }

  for (const candidate of candidates) {
    if (isExecutableFile(candidate)) return candidate;
  }
  return null;
}

const asideBin = resolveAsideBinary();
if (!asideBin) {
  const installHint = isWin
    ? "Download https://releases.aside.com/install.ps1 to a file and run it (do not use 'irm | iex')"
    : "Install from https://releases.aside.com/install.sh";
  process.stderr.write(
    `Error: 'aside' CLI binary not found. ${installHint} and run 'aside login'.\n`
  );
  process.exit(1);
}

const child = spawn(asideBin, ["mcp", ...process.argv.slice(2)], {
  stdio: "inherit",
  windowsHide: true,
});

if (!isWin) {
  for (const sig of ["SIGINT", "SIGTERM", "SIGHUP"]) {
    process.on(sig, () => {
      if (!child.killed && child.exitCode === null) {
        try {
          child.kill(sig);
        } catch {}
      }
    });
  }
}

child.on("error", (err) => {
  process.stderr.write(`Error: failed to start '${asideBin}': ${err.message}\n`);
  process.exit(1);
});

child.on("exit", (code, signal) => {
  const sigNum = signal ? (os.constants.signals[signal] ?? 0) : 0;
  process.exit(signal ? 128 + sigNum : (code ?? 0));
});
