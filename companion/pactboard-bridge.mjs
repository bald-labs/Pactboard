#!/usr/bin/env node
/**
 * Pactboard Discord bridge companion
 *
 * WoW Forever addons cannot HTTP. Pactboard queues events in SavedVariables
 * (Pactboard.lua). This process polls that file and POSTs to a Discord webhook.
 *
 * Usage:
 *   cp config.example.json config.json   # set webhookUrl + wowDir
 *   node pactboard-bridge.mjs
 *
 * Events flush when the game writes SavedVariables (/reload or logout).
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const CONFIG_PATH = path.join(__dirname, "config.json");
const STATE_PATH = path.join(__dirname, "state.json");

const DEFAULTS = {
  webhookUrl: "",
  wowDir: "",
  savedVariablesPath: "",
  pollMs: 2000,
  dryRun: false,
  username: "Pactboard",
};

function loadJson(file, fallback) {
  try {
    return { ...fallback, ...JSON.parse(fs.readFileSync(file, "utf8")) };
  } catch {
    return { ...fallback };
  }
}

function saveJson(file, data) {
  fs.writeFileSync(file, JSON.stringify(data, null, 2) + "\n");
}

function findSavedVariablesLua(cfg) {
  if (cfg.savedVariablesPath && fs.existsSync(cfg.savedVariablesPath)) {
    return cfg.savedVariablesPath;
  }
  const root = cfg.wowDir;
  if (!root) return null;
  const wtf = path.join(root, "WTF", "Account");
  if (!fs.existsSync(wtf)) return null;
  const hits = [];
  for (const account of fs.readdirSync(wtf)) {
    for (const name of ["Pactboard.lua", "Haven.lua", "ThePact.lua"]) {
      const candidate = path.join(wtf, account, "SavedVariables", name);
      if (fs.existsSync(candidate)) hits.push(candidate);
    }
  }
  if (hits.length === 0) return null;
  hits.sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
  return hits[0];
}

/** Parse PactboardDB / HavenDB = { ... } from WoW SavedVariables Lua (simple subset). */
function parseDiscordQueue(luaText) {
  let start = -1;
  for (const key of ["PactboardDB", "HavenDB", "ThePactDB"]) {
    start = luaText.indexOf(key);
    if (start >= 0) break;
  }
  if (start < 0) return { queue: [], webhook: "" };
  const discordIdx = luaText.indexOf("discord", start);
  if (discordIdx < 0) return { queue: [], webhook: "" };

  // Limit scan to the discord settings region (until a likely sibling key)
  const region = luaText.slice(discordIdx, discordIdx + 200000);

  let webhook = "";
  const wh = region.match(/\[?"?webhook"?\]?\s*=\s*"([^"]*)"/);
  if (wh) webhook = wh[1];

  const queue = [];
  // Match every queue row table that has id + kind + content (order-flexible)
  const chunks = region.split(/\n\s*\{/);
  for (const chunk of chunks) {
    const id = chunk.match(/\[?"?id"?\]?\s*=\s*"([^"]+)"/);
    const kind = chunk.match(/\[?"?kind"?\]?\s*=\s*"([^"]+)"/);
    const content = chunk.match(/\[?"?content"?\]?\s*=\s*"((?:\\.|[^"\\])*)"/);
    if (id && kind && content) {
      queue.push({
        id: id[1],
        kind: kind[1],
        content: content[1]
          .replace(/\\n/g, "\n")
          .replace(/\\"/g, '"')
          .replace(/\\\\/g, "\\"),
      });
    }
  }
  return { queue, webhook };
}

function embedColor(kind) {
  if (kind === "craft") return 0xd4af37;
  if (kind === "trade") return 0xc4a035;
  if (kind === "alert") return 0x55a868;
  if (kind === "digest") return 0x8b7355;
  if (kind === "guild") return 0x5865f2;
  return 0xd4af37;
}

async function postDiscord(webhookUrl, entry, username, dryRun) {
  const payload = {
    username: username || "Pactboard",
    content: entry.kind === "guild" ? entry.content : undefined,
    embeds:
      entry.kind === "guild"
        ? undefined
        : [
            {
              title: `Pactboard · ${entry.kind}`,
              description: entry.content.slice(0, 4000),
              color: embedColor(entry.kind),
              timestamp: new Date((entry.t || Date.now() / 1000) * 1000).toISOString(),
            },
          ],
  };
  if (entry.kind === "guild") {
    payload.content = entry.content.slice(0, 1900);
  }
  if (dryRun) {
    console.log("[dry-run]", entry.kind, entry.id, entry.content.slice(0, 120));
    return true;
  }
  const res = await fetch(webhookUrl, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Discord ${res.status}: ${text.slice(0, 200)}`);
  }
  return true;
}

async function tick(cfg, state) {
  const luaPath = findSavedVariablesLua(cfg);
  if (!luaPath) {
    return { ok: false, reason: "Pactboard.lua not found — set wowDir or savedVariablesPath" };
  }
  const lua = fs.readFileSync(luaPath, "utf8");
  const { queue, webhook: svWebhook } = parseDiscordQueue(lua);
  const webhookUrl = cfg.webhookUrl || svWebhook;
  if (!webhookUrl) {
    return { ok: false, reason: "No webhookUrl in config.json or Pactboard settings" };
  }

  state.sent = state.sent || {};
  let posted = 0;
  // Oldest first
  const ordered = [...queue].reverse();
  for (const entry of ordered) {
    if (state.sent[entry.id]) continue;
    try {
      await postDiscord(webhookUrl, entry, cfg.username, cfg.dryRun);
      state.sent[entry.id] = Date.now();
      posted += 1;
      // Discord rate limit soft pad
      await new Promise((r) => setTimeout(r, 350));
    } catch (err) {
      console.error("Post failed:", err.message || err);
      break;
    }
  }
  // Prune sent map
  const ids = new Set(queue.map((e) => e.id));
  for (const id of Object.keys(state.sent)) {
    if (!ids.has(id) && Date.now() - state.sent[id] > 7 * 86400000) {
      delete state.sent[id];
    }
  }
  saveJson(STATE_PATH, state);
  return { ok: true, luaPath, queued: queue.length, posted };
}

async function main() {
  if (!fs.existsSync(CONFIG_PATH)) {
    console.error("Missing config.json — copy config.example.json and edit webhookUrl + wowDir");
    process.exit(1);
  }
  const cfg = loadJson(CONFIG_PATH, DEFAULTS);
  const state = loadJson(STATE_PATH, { sent: {} });
  const once = process.argv.includes("--once");
  console.log("Pactboard Discord bridge" + (once ? " (once)" : " running"));
  console.log(`  poll ${cfg.pollMs}ms · dryRun=${!!cfg.dryRun}`);
  if (cfg.webhookUrl) console.log("  webhook: (from config.json)");
  else console.log("  webhook: (will use in-game /pact bridge <url> if set)");

  const loop = async () => {
    try {
      const result = await tick(cfg, state);
      if (!result.ok) {
        console.warn(result.reason);
      } else if (result.posted > 0) {
        console.log(
          `Posted ${result.posted} · queue saw ${result.queued} · ${result.luaPath}`,
        );
      } else if (once) {
        console.log(`Nothing new · queue saw ${result.queued}`);
      }
    } catch (err) {
      console.error(err);
    }
  };

  await loop();
  if (once) return;
  setInterval(loop, Math.max(1000, Number(cfg.pollMs) || 2000));
}

main();
