#!/usr/bin/env node
/**
 * Pactboard Discord bridge companion
 *
 * 1) Polls Pactboard.lua SavedVariables and POSTs queue events to a webhook.
 * 2) Optional Discord bot mode: character verify (!pact CODE) assigns
 *    Mercenary Pact role and removes Pending Verify.
 *
 * Usage:
 *   cp config.example.json config.json
 *   node pactboard-bridge.mjs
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
  // Bot verify (optional — leave blank to keep webhook-only)
  botToken: "",
  guildId: "",
  verifyChannelId: "",
  memberRoleId: "",
  pendingRoleId: "",
  verifyPrefix: "!pact",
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

/** Parse PactboardDB discord.queue (+ webhook) from SavedVariables Lua. */
function parseDiscordQueue(luaText) {
  let start = -1;
  for (const key of ["PactboardDB", "HavenDB", "ThePactDB"]) {
    start = luaText.indexOf(key);
    if (start >= 0) break;
  }
  if (start < 0) return { queue: [], webhook: "" };
  const discordIdx = luaText.indexOf("discord", start);
  if (discordIdx < 0) return { queue: [], webhook: "" };

  const region = luaText.slice(discordIdx, discordIdx + 200000);

  let webhook = "";
  const wh = region.match(/\[?"?webhook"?\]?\s*=\s*"([^"]*)"/);
  if (wh) webhook = wh[1];

  const queue = [];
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
  if (kind === "verify") return 0x5865f2;
  return 0xd4af37;
}

async function discordApi(cfg, method, apiPath, body) {
  const res = await fetch(`https://discord.com/api/v10${apiPath}`, {
    method,
    headers: {
      Authorization: `Bot ${cfg.botToken}`,
      "Content-Type": "application/json",
      "User-Agent": "PactboardBridge (https://github.com/mercenary-pact, 3.6)",
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Discord API ${res.status} ${apiPath}: ${text.slice(0, 240)}`);
  }
  if (res.status === 204) return null;
  return res.json();
}

function parseVerifyContent(content) {
  // VERIFY|CODE|Name-Realm|Short
  const m = String(content || "").match(/^VERIFY\|([A-Z0-9]+)\|([^|]+)\|([^|]+)$/i);
  if (!m) return null;
  return { code: m[1].toUpperCase(), key: m[2], short: m[3] };
}

async function postDiscord(webhookUrl, entry, username, dryRun) {
  if (entry.kind === "verify") {
    // Handled by bot path; still allow a soft channel notice via webhook if desired
    const parsed = parseVerifyContent(entry.content);
    const payload = {
      username: username || "Pactboard",
      embeds: [
        {
          title: "Character verify started",
          description: parsed
            ? `**${parsed.short}** — paste \`!pact ${parsed.code}\` in the verify channel.`
            : entry.content.slice(0, 400),
          color: embedColor("verify"),
          timestamp: new Date().toISOString(),
        },
      ],
    };
    if (dryRun) {
      console.log("[dry-run] verify notice", entry.id);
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

function botConfigured(cfg) {
  return !!(cfg.botToken && cfg.guildId && cfg.verifyChannelId && cfg.memberRoleId);
}

async function ingestVerifyQueue(cfg, state, queue) {
  state.pendingVerifies = state.pendingVerifies || {};
  for (const entry of queue) {
    if (entry.kind !== "verify") continue;
    const parsed = parseVerifyContent(entry.content);
    if (!parsed) continue;
    state.pendingVerifies[parsed.code] = {
      ...parsed,
      id: entry.id,
      at: Date.now(),
    };
  }
  // Expire after 30 minutes
  for (const [code, row] of Object.entries(state.pendingVerifies)) {
    if (Date.now() - (row.at || 0) > 30 * 60 * 1000) {
      delete state.pendingVerifies[code];
    }
  }
}

async function applyRoles(cfg, userId, dryRun) {
  if (dryRun) {
    console.log("[dry-run] roles for", userId, "+member", cfg.memberRoleId, "-pending", cfg.pendingRoleId || "(none)");
    return;
  }
  await discordApi(cfg, "PUT", `/guilds/${cfg.guildId}/members/${userId}/roles/${cfg.memberRoleId}`, {});
  if (cfg.pendingRoleId) {
    try {
      await discordApi(
        cfg,
        "DELETE",
        `/guilds/${cfg.guildId}/members/${userId}/roles/${cfg.pendingRoleId}`,
      );
    } catch (err) {
      console.warn("Pending role remove:", err.message || err);
    }
  }
}

async function pollVerifyChannel(cfg, state) {
  if (!botConfigured(cfg)) return { matched: 0 };
  const pending = state.pendingVerifies || {};
  if (Object.keys(pending).length === 0) return { matched: 0 };

  const messages = await discordApi(
    cfg,
    "GET",
    `/channels/${cfg.verifyChannelId}/messages?limit=30`,
  );
  let matched = 0;
  const prefix = (cfg.verifyPrefix || "!pact").toLowerCase();
  state.handledMessageIds = state.handledMessageIds || {};

  for (const msg of messages || []) {
    if (!msg?.id || state.handledMessageIds[msg.id]) continue;
    const content = String(msg.content || "").trim();
    const lower = content.toLowerCase();
    if (!lower.startsWith(prefix)) continue;
    const code = content.slice(prefix.length).trim().split(/\s+/)[0]?.toUpperCase();
    if (!code || !pending[code]) continue;

    const row = pending[code];
    try {
      await applyRoles(cfg, msg.author.id, cfg.dryRun);
      const reply = `Verified **${row.short}** ↔ <@${msg.author.id}>. Welcome to Mercenary Pact.`;
      if (!cfg.dryRun) {
        await discordApi(cfg, "POST", `/channels/${cfg.verifyChannelId}/messages`, {
          content: reply,
          message_reference: { message_id: msg.id },
        });
      } else {
        console.log("[dry-run]", reply);
      }
      state.handledMessageIds[msg.id] = Date.now();
      delete state.pendingVerifies[code];
      matched += 1;
      console.log(`Verified ${row.short} → Discord ${msg.author.username} (${msg.author.id})`);
    } catch (err) {
      console.error("Verify failed:", err.message || err);
    }
  }

  // prune handled ids
  for (const [id, at] of Object.entries(state.handledMessageIds)) {
    if (Date.now() - at > 7 * 86400000) delete state.handledMessageIds[id];
  }
  return { matched };
}

async function tick(cfg, state) {
  const luaPath = findSavedVariablesLua(cfg);
  if (!luaPath) {
    return { ok: false, reason: "Pactboard.lua not found — set wowDir or savedVariablesPath" };
  }
  const lua = fs.readFileSync(luaPath, "utf8");
  const { queue, webhook: svWebhook } = parseDiscordQueue(lua);
  const webhookUrl = cfg.webhookUrl || svWebhook;

  await ingestVerifyQueue(cfg, state, queue);

  let posted = 0;
  if (webhookUrl) {
    state.sent = state.sent || {};
    const ordered = [...queue].reverse();
    for (const entry of ordered) {
      if (state.sent[entry.id]) continue;
      try {
        await postDiscord(webhookUrl, entry, cfg.username, cfg.dryRun);
        state.sent[entry.id] = Date.now();
        posted += 1;
        await new Promise((r) => setTimeout(r, 350));
      } catch (err) {
        console.error("Post failed:", err.message || err);
        break;
      }
    }
    const ids = new Set(queue.map((e) => e.id));
    for (const id of Object.keys(state.sent)) {
      if (!ids.has(id) && Date.now() - state.sent[id] > 7 * 86400000) {
        delete state.sent[id];
      }
    }
  } else if (!botConfigured(cfg)) {
    return { ok: false, reason: "No webhookUrl / botToken — set companion/config.json" };
  }

  let verified = 0;
  if (botConfigured(cfg)) {
    try {
      const result = await pollVerifyChannel(cfg, state);
      verified = result.matched || 0;
    } catch (err) {
      console.error("Verify poll failed:", err.message || err);
    }
  }

  saveJson(STATE_PATH, state);
  return { ok: true, luaPath, queued: queue.length, posted, verified };
}

async function main() {
  if (!fs.existsSync(CONFIG_PATH)) {
    console.error("Missing config.json — copy config.example.json and edit webhookUrl + wowDir");
    process.exit(1);
  }
  const cfg = loadJson(CONFIG_PATH, DEFAULTS);
  const state = loadJson(STATE_PATH, { sent: {}, pendingVerifies: {}, handledMessageIds: {} });
  const once = process.argv.includes("--once");
  console.log("Pactboard Discord bridge" + (once ? " (once)" : " running"));
  console.log(`  poll ${cfg.pollMs}ms · dryRun=${!!cfg.dryRun}`);
  if (cfg.webhookUrl) console.log("  webhook: (from config.json)");
  else console.log("  webhook: (will use in-game /pact bridge <url> if set)");
  if (botConfigured(cfg)) console.log("  verify bot: ON · !pact CODE in verify channel");
  else console.log("  verify bot: OFF (set botToken, guildId, verifyChannelId, memberRoleId)");

  const loop = async () => {
    try {
      const result = await tick(cfg, state);
      if (!result.ok) {
        console.warn(result.reason);
      } else if (result.posted > 0 || result.verified > 0) {
        console.log(
          `Posted ${result.posted} · verified ${result.verified} · queue ${result.queued} · ${result.luaPath}`,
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
