#!/usr/bin/env node
/**
 * One-time helper: find Forever + Pactboard AddOns and save wowDir.
 *
 *   node setup-wowdir.mjs
 *   node setup-wowdir.mjs "D:\\Games\\World of Warcraft\\_forever_"
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const CONFIG_PATH = path.join(__dirname, "config.json");

function hasPactboard(wowDir) {
  return fs.existsSync(path.join(wowDir, "Interface", "AddOns", "Pactboard", "Pactboard.toc"));
}

function main() {
  const arg = process.argv[2];
  const cfg = fs.existsSync(CONFIG_PATH)
    ? JSON.parse(fs.readFileSync(CONFIG_PATH, "utf8"))
    : {};

  const candidates = [];
  const push = (p) => {
    if (!p) return;
    const resolved = path.resolve(p);
    if (hasPactboard(resolved) && !candidates.includes(resolved)) candidates.push(resolved);
  };

  if (arg) push(arg);

  // companion living at Interface/AddOns/Pactboard/companion → wow root is ../../..
  push(path.resolve(__dirname, "..", "..", ".."));

  const home = process.env.USERPROFILE || process.env.HOME || "";
  const bases = [
    process.env["ProgramFiles(x86)"],
    process.env.ProgramFiles,
    "C:\\",
    "D:\\",
    "E:\\",
    "F:\\",
    path.join(home, "Games"),
    "C:\\Games",
    "D:\\Games",
    "E:\\Games",
  ].filter(Boolean);

  for (const base of bases) {
    if (!fs.existsSync(base)) continue;
    push(path.join(base, "World of Warcraft", "_forever_"));
    push(path.join(base, "WoW", "_forever_"));
    push(path.join(base, "_forever_"));
    try {
      for (const ent of fs.readdirSync(base, { withFileTypes: true })) {
        if (!ent.isDirectory()) continue;
        if (/warcraft|wow|forever|softcore/i.test(ent.name)) {
          push(path.join(base, ent.name, "_forever_"));
        }
        if (ent.name === "_forever_") push(path.join(base, ent.name));
      }
    } catch {
      /* ignore */
    }
  }

  if (!candidates.length) {
    console.error("Could not find Forever with Pactboard installed.");
    console.error("1) Install Pactboard into Forever Interface\\AddOns");
    console.error("2) Re-run:");
    console.error('   node setup-wowdir.mjs "C:\\\\Path\\\\To\\\\_forever_"');
    process.exit(1);
  }

  console.log("Found:");
  for (const c of candidates) console.log(" ", c);

  cfg.wowDir = candidates[0];
  if (!fs.existsSync(CONFIG_PATH) && fs.existsSync(path.join(__dirname, "config.example.json"))) {
    Object.assign(
      cfg,
      JSON.parse(fs.readFileSync(path.join(__dirname, "config.example.json"), "utf8")),
      cfg,
    );
  }
  fs.writeFileSync(CONFIG_PATH, JSON.stringify(cfg, null, 2) + "\n");
  console.log("\nSaved wowDir to config.json:");
  console.log(" ", cfg.wowDir);
  console.log("\nRestart bridge:");
  console.log("  node pactboard-bridge.mjs");
}

main();
