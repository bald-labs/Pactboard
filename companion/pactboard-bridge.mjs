#!/usr/bin/env node
/**
 * Pactboard Discord bridge companion
 *
 * 1) Polls Pactboard.lua SavedVariables and POSTs queue events to a webhook.
 * 2) Optional Discord bot mode:
 *    - character verify (!pact Name CODE) assigns Mercenary Pact role
 *    - alt guild invite (!pact invite CharacterName) pings the guild
 *
 * Usage:
 *   cp config.example.json config.json
 *   node pactboard-bridge.mjs
 */

import fs from "node:fs";
import path from "node:path";
import { execSync } from "node:child_process";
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
  verifySecret: "MercPactVerify",
  // Optional: channel for !pact invite (defaults to verifyChannelId + name match)
  inviteChannelId: "",
  // Extra invite channel snowflakes (comma-separated string or array)
  inviteChannelIds: [],
  // Channel names to auto-poll for !pact invite (matched case-insensitively)
  inviteChannelNames: ["mercenary-pactboard", "get-verified"],
  // Optional Discord role id to ping on invite requests (e.g. officers)
  invitePingRoleId: "",
  // Optional: absolute path to Interface/AddOns/Pactboard (auto-detected when possible)
  addonDir: "",
};

function loadJson(file, fallback) {
  try {
    // PowerShell Set-Content -Encoding utf8 writes a BOM; strip it or JSON.parse fails
    // and we'd silently fall back to empty defaults (bot looks "OFF").
    let text = fs.readFileSync(file, "utf8");
    if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);
    text = text.replace(/^\uFEFF/, "");
    return { ...fallback, ...JSON.parse(text) };
  } catch (err) {
    console.error(`Failed to read ${file}:`, err.message || err);
    return { ...fallback };
  }
}

function saveJson(file, data) {
  fs.writeFileSync(file, JSON.stringify(data, null, 2) + "\n");
}

function isGameAddonDir(dir) {
  if (!dir) return false;
  const n = path.resolve(dir).replace(/\\/g, "/").toLowerCase();
  return n.includes("/interface/addons/pactboard");
}

function persistWowDir(cfg, wowDir) {
  if (!wowDir || !CONFIG_PATH) return;
  try {
    if (path.resolve(String(cfg.wowDir || "")) === path.resolve(wowDir)) return;
    const raw = fs.existsSync(CONFIG_PATH)
      ? JSON.parse(fs.readFileSync(CONFIG_PATH, "utf8"))
      : {};
    raw.wowDir = wowDir;
    fs.writeFileSync(CONFIG_PATH, JSON.stringify(raw, null, 2) + "\n");
    cfg.wowDir = wowDir;
    console.log(`  saved wowDir → config.json (${wowDir})`);
  } catch (err) {
    console.warn("  could not save wowDir:", err.message || err);
  }
}

function listDirSafe(dir) {
  try {
    return fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return [];
  }
}

/** Find Forever roots (_forever_) on this machine. */
function guessWowRoots(cfg) {
  const roots = [];
  const push = (p) => {
    if (!p) return;
    const resolved = path.resolve(p);
    if (!roots.includes(resolved) && fs.existsSync(resolved)) roots.push(resolved);
  };
  push(cfg.wowDir);
  push(process.env.WOW_FOREVER_DIR);
  push(process.env.WOW_DIR);

  const pf86 = process.env["ProgramFiles(x86)"] || "C:\\Program Files (x86)";
  const pf = process.env.ProgramFiles || "C:\\Program Files";
  const home = process.env.USERPROFILE || process.env.HOME || "";
  const bases = [
    pf86,
    pf,
    "C:\\",
    "D:\\",
    "E:\\",
    "F:\\",
    path.join(home, "Games"),
    path.join(home, "Game"),
    path.join(home, "OneDrive", "Games"),
    "C:\\Games",
    "D:\\Games",
    "E:\\Games",
    "C:\\Blizzard",
    "D:\\Blizzard",
  ];

  for (const base of bases) {
    if (!base || !fs.existsSync(base)) continue;
    push(path.join(base, "World of Warcraft", "_forever_"));
    push(path.join(base, "WoW", "_forever_"));
    push(path.join(base, "_forever_"));
    push(path.join(base, "World of Warcraft SoftCore", "_forever_"));
    push(path.join(base, "Forever", "_forever_"));
    // Discover *_forever_* / World of Warcraft children
    for (const ent of listDirSafe(base)) {
      if (!ent.isDirectory()) continue;
      if (ent.name === "_forever_") push(path.join(base, ent.name));
      if (/warcraft|wow|forever|softcore/i.test(ent.name)) {
        push(path.join(base, ent.name, "_forever_"));
        for (const child of listDirSafe(path.join(base, ent.name))) {
          if (child.isDirectory() && child.name === "_forever_") {
            push(path.join(base, ent.name, child.name));
          }
        }
      }
    }
  }

  // Windows registry InstallPath (classic WoW) — Forever often sits beside it.
  // stdio ignore: missing key prints noisy "ERROR: The system was unable to find..."
  if (process.platform === "win32") {
    try {
      const out = execSync(
        'reg query "HKLM\\SOFTWARE\\WOW6432Node\\Blizzard Entertainment\\World of Warcraft" /v InstallPath',
        { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] },
      );
      const m = out.match(/InstallPath\s+REG_SZ\s+(.+)/i);
      if (m) {
        const install = m[1].trim();
        push(install);
        push(path.join(path.dirname(install), "_forever_"));
        push(path.join(install, "_forever_"));
      }
    } catch {
      /* registry missing is fine */
    }
  }

  return roots;
}

/** Game AddOns/Pactboard folders only (where Forever actually loads the addon). */
function findPactboardAddonDirs(cfg) {
  const hits = new Map(); // lowerPath -> resolved path (dedupe AddOns vs Addons on Windows)
  const add = (dir) => {
    if (!dir) return;
    try {
      const resolved = path.resolve(dir);
      if (fs.existsSync(path.join(resolved, "Pactboard.toc")) && isGameAddonDir(resolved)) {
        hits.set(resolved.toLowerCase(), resolved);
      }
    } catch {
      /* ignore */
    }
  };

  add(cfg.addonDir);
  // companion shipped inside Interface/AddOns/Pactboard/companion
  add(path.resolve(__dirname, ".."));

  for (const root of guessWowRoots(cfg)) {
    add(path.join(root, "Interface", "AddOns", "Pactboard"));
    add(path.join(root, "Interface", "Addons", "Pactboard"));
  }

  const list = [...hits.values()];
  // If we found a game install, remember wowDir for next time
  if (list.length && !cfg.wowDir) {
    for (const dir of list) {
      const n = dir.replace(/\\/g, "/");
      const idx = n.toLowerCase().indexOf("/interface/addons/pactboard");
      if (idx > 0) {
        persistWowDir(cfg, path.resolve(n.slice(0, idx)));
        break;
      }
    }
  }

  return list;
}

function findSavedVariablesLua(cfg) {
  if (cfg.savedVariablesPath && fs.existsSync(cfg.savedVariablesPath)) {
    return cfg.savedVariablesPath;
  }
  const roots = guessWowRoots(cfg);
  const hits = [];
  for (const root of roots) {
    const wtf = path.join(root, "WTF", "Account");
    if (!fs.existsSync(wtf)) continue;
    for (const account of fs.readdirSync(wtf)) {
      for (const name of ["Pactboard.lua", "Haven.lua", "ThePact.lua"]) {
        const candidate = path.join(wtf, account, "SavedVariables", name);
        if (fs.existsSync(candidate)) hits.push(candidate);
      }
    }
  }
  if (hits.length === 0) return null;
  hits.sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
  return hits[0];
}

let _lastInviteDropBody = "";
let _lastInviteDropLogAt = 0;

/** Write InviteDrop.lua so in-game Pactboard can seed Atlas (and guild-broadcast). */
function writeInviteDrop(addonDirs, invites, { forceLog = false } = {}) {
  const now = Math.floor(Date.now() / 1000);
  const lines = [
    "-- Auto-generated by companion/pactboard-bridge.mjs — do not edit",
    `PactboardInviteDropAt = ${now}`,
    "PactboardInviteDrop = {",
  ];
  // Stable order so unchanged invites don't rewrite every poll
  const entries = Object.entries(invites || {})
    .filter(([, row]) => row && row.status !== "done")
    .sort((a, b) => String(a[0]).localeCompare(String(b[0])));
  for (const [id, row] of entries) {
    lines.push(`  ["${escLua(id)}"] = {`);
    lines.push(`    ["id"] = "${escLua(id)}",`);
    lines.push(`    ["altName"] = "${escLua(row.altName)}",`);
    lines.push(`    ["requester"] = "${escLua(row.requester)}",`);
    lines.push(`    ["note"] = "${escLua(row.note || "via Discord")}",`);
    lines.push(`    ["status"] = "${escLua(row.status || "open")}",`);
    lines.push(`    ["created"] = ${Number(row.created) || now},`);
    lines.push("  },");
  }
  lines.push("}");
  lines.push("");
  // Compare without the timestamp line so we don't rewrite every 2s
  const body = lines.join("\n");
  const bodyKey = body.replace(/PactboardInviteDropAt = \d+/, "PactboardInviteDropAt = 0");
  const changed = bodyKey !== _lastInviteDropBody;
  if (!changed && !forceLog) {
    return addonDirs?.length || 0;
  }
  _lastInviteDropBody = bodyKey;
  let wrote = 0;
  for (const dir of addonDirs || []) {
    try {
      fs.writeFileSync(path.join(dir, "InviteDrop.lua"), body);
      wrote += 1;
    } catch (err) {
      console.warn(`  InviteDrop write failed (${dir}):`, err.message || err);
    }
  }
  const quiet = Date.now() - _lastInviteDropLogAt < 30000 && !forceLog;
  if (wrote && (!quiet || changed || forceLog)) {
    _lastInviteDropLogAt = Date.now();
    for (const dir of addonDirs || []) {
      console.log(`  InviteDrop.lua → ${dir}`);
    }
  }
  return wrote;
}

function escLua(value) {
  return String(value ?? "")
    .replace(/\\/g, "\\\\")
    .replace(/"/g, '\\"')
    .replace(/\r/g, " ")
    .replace(/\n/g, " ");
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
  if (kind === "altinvite") return 0xe67e22;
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

/**
 * Keep a Gateway session open so Discord shows the bot as Online.
 * Verify still works via REST polling even if WebSocket is unavailable.
 */
function startGatewayPresence(cfg) {
  const WS = globalThis.WebSocket;
  if (!WS) {
    console.warn(
      "  discord presence: WebSocket missing (upgrade Node.js 22+) — verify still works, list stays Offline",
    );
    return;
  }

  let ws = null;
  let seq = null;
  let heartbeatTimer = null;
  let reconnectTimer = null;
  let gatewayUrl = null;

  const clearHeartbeat = () => {
    if (heartbeatTimer) clearInterval(heartbeatTimer);
    heartbeatTimer = null;
  };

  const scheduleReconnect = () => {
    if (reconnectTimer) return;
    reconnectTimer = setTimeout(() => {
      reconnectTimer = null;
      connect();
    }, 5000);
  };

  const identify = () => {
    if (!ws || ws.readyState !== WS.OPEN) return;
    ws.send(
      JSON.stringify({
        op: 2,
        d: {
          token: cfg.botToken,
          intents: 0,
          properties: {
            os: process.platform,
            browser: "pactboard-bridge",
            device: "pactboard-bridge",
          },
          presence: {
            status: "online",
            afk: false,
            since: null,
            activities: [{ name: "Mercenary Pact verify", type: 3 }],
          },
        },
      }),
    );
  };

  const connect = async () => {
    try {
      if (!gatewayUrl) {
        const info = await discordApi(cfg, "GET", "/gateway/bot");
        gatewayUrl = `${info.url}/?v=10&encoding=json`;
      }
      clearHeartbeat();
      ws = new WS(gatewayUrl);

      ws.addEventListener("open", () => {
        // Hello arrives as first op 10 packet
      });

      ws.addEventListener("message", (ev) => {
        let pkt;
        try {
          pkt = JSON.parse(String(ev.data));
        } catch {
          return;
        }
        if (pkt.s != null) seq = pkt.s;

        if (pkt.op === 10) {
          const interval = Number(pkt.d?.heartbeat_interval) || 41250;
          clearHeartbeat();
          heartbeatTimer = setInterval(() => {
            if (ws && ws.readyState === WS.OPEN) {
              ws.send(JSON.stringify({ op: 1, d: seq }));
            }
          }, interval);
          identify();
          return;
        }

        if (pkt.op === 0 && pkt.t === "READY") {
          const name = pkt.d?.user?.username || "bot";
          console.log(`  discord: ONLINE as ${name}`);
          return;
        }

        if (pkt.op === 7) {
          try {
            ws.close();
          } catch {
            /* ignore */
          }
          return;
        }

        if (pkt.op === 9) {
          gatewayUrl = null;
          try {
            ws.close();
          } catch {
            /* ignore */
          }
        }
      });

      ws.addEventListener("close", () => {
        clearHeartbeat();
        console.warn("  discord: gateway closed — reconnecting…");
        scheduleReconnect();
      });

      ws.addEventListener("error", () => {
        // close handler reconnects
      });
    } catch (err) {
      console.error("  discord presence failed:", err.message || err);
      scheduleReconnect();
    }
  };

  connect();
}

const VERIFY_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

/** Must match Pactboard Discord.MakeVerifyCode exactly. */
function normalizeVerifyName(shortName) {
  // Forever spaced names → single token (Bald Templar → Bald-Templar)
  return String(shortName || "")
    .trim()
    .replace(/\s+/g, "-");
}

function makeVerifyCode(secret, shortName, day) {
  const name = normalizeVerifyName(shortName);
  const s = `${String(secret || "MercPactVerify")}|${name}|${day}`.toUpperCase();
  let h = 0;
  for (let i = 0; i < s.length; i++) {
    h = (h * 33 + s.charCodeAt(i)) % 2147483647;
  }
  let out = "";
  for (let i = 0; i < 6; i++) {
    const idx = h % VERIFY_ALPHABET.length;
    out += VERIFY_ALPHABET[idx];
    h = Math.floor(h / VERIFY_ALPHABET.length);
    if (h < 1) h = (h + 2147483647) % 2147483647;
  }
  return out;
}

/** Must match Pactboard Discord.SecretFingerprint exactly. */
function secretFingerprint(secret) {
  const s = String(secret || "MercPactVerify");
  let h = 0;
  for (let i = 0; i < s.length; i++) {
    h = (h * 33 + s.charCodeAt(i)) % 1000000;
  }
  return String(h).padStart(6, "0");
}

/** Patch a top-level PactboardDB table block (heartbeat, discordAltInvites, …). */
function patchDbBlock(luaPath, key, blockBody) {
  if (!luaPath || !fs.existsSync(luaPath)) return false;
  let lua = fs.readFileSync(luaPath, "utf8");
  const block = `["${key}"] = {\n${blockBody}\t}`;
  const re = new RegExp(`\\["${key}"\\]\\s*=\\s*\\{[\\s\\S]*?\\n\\t\\}`);
  if (re.test(lua)) {
    lua = lua.replace(re, block);
  } else if (/PactboardDB\s*=\s*\{/.test(lua)) {
    lua = lua.replace(/PactboardDB\s*=\s*\{/, `PactboardDB = {\n\t${block},`);
  } else if (/HavenDB\s*=\s*\{/.test(lua)) {
    lua = lua.replace(/HavenDB\s*=\s*\{/, `HavenDB = {\n\t${block},`);
  } else {
    return false;
  }
  fs.writeFileSync(luaPath, lua);
  return true;
}

/** Patch companionHeartbeat into Pactboard SavedVariables (visible after next login / when logged out). */
function writeCompanionHeartbeat(luaPath, status) {
  const body =
    `\t\t["at"] = ${Number(status.at) || Math.floor(Date.now() / 1000)},\n` +
    `\t\t["bot"] = ${status.bot ? "true" : "false"},\n` +
    `\t\t["ok"] = ${status.ok !== false ? "true" : "false"},\n` +
    `\t\t["secretFp"] = "${escLua(status.secretFp)}",\n` +
    `\t\t["botName"] = "${escLua(status.botName)}",\n` +
    `\t\t["lastPoll"] = ${Number(status.lastPoll) || 0},\n` +
    `\t\t["detail"] = "${escLua(status.detail)}",\n`;
  return patchDbBlock(luaPath, "companionHeartbeat", body);
}

/** Open Discord alt-invite requests for the in-game Atlas board (needs wowDir). */
function writeDiscordAltInvites(luaPath, invites) {
  const lines = [];
  for (const [id, row] of Object.entries(invites || {})) {
    if (!row || row.status === "done") continue;
    lines.push(
      `\t\t["${escLua(id)}"] = {\n` +
        `\t\t\t["id"] = "${escLua(id)}",\n` +
        `\t\t\t["altName"] = "${escLua(row.altName)}",\n` +
        `\t\t\t["requester"] = "${escLua(row.requester)}",\n` +
        `\t\t\t["note"] = "${escLua(row.note)}",\n` +
        `\t\t\t["status"] = "${escLua(row.status || "open")}",\n` +
        `\t\t\t["created"] = ${Number(row.created) || Math.floor(Date.now() / 1000)},\n` +
        `\t\t},\n`,
    );
  }
  return patchDbBlock(luaPath, "discordAltInvites", lines.join(""));
}

function dayBucket(ts = Date.now()) {
  return Math.floor(ts / 86400000);
}

function parseVerifyContent(content) {
  // VERIFY|CODE|Name-Realm|Short  (optional webhook notice from addon queue)
  const m = String(content || "").match(/^VERIFY\|([A-Z0-9]+)\|([^|]+)\|([^|]+)$/i);
  if (!m) return null;
  return { code: m[1].toUpperCase(), key: m[2], short: m[3] };
}

function codeValid(cfg, shortName, code) {
  const want = String(code || "").toUpperCase();
  const secret = cfg.verifySecret || "MercPactVerify";
  const today = dayBucket();
  for (const day of [today, today - 1, today + 1]) {
    if (makeVerifyCode(secret, shortName, day) === want) return true;
  }
  return false;
}

class DiscordRateLimitError extends Error {
  constructor(retryAfterSec, body) {
    super(`Discord 429: rate limited, retry in ${retryAfterSec}s`);
    this.retryAfterSec = retryAfterSec;
    this.body = body;
  }
}

async function discordWebhookPost(webhookUrl, payload) {
  const res = await fetch(webhookUrl, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (res.status === 429) {
    const text = await res.text();
    let retryAfter = Number(res.headers.get("retry-after")) || 1;
    try {
      const j = JSON.parse(text);
      if (j.retry_after != null) retryAfter = Number(j.retry_after) || retryAfter;
    } catch {
      /* ignore */
    }
    throw new DiscordRateLimitError(retryAfter, text.slice(0, 200));
  }
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Discord ${res.status}: ${text.slice(0, 200)}`);
  }
  return true;
}

async function postDiscord(webhookUrl, entry, username, dryRun) {
  if (entry.kind === "altinvite") {
    // Plain text (not embeds) so Forever guild↔Discord sync can mirror into game chat.
    const payload = {
      username: username || "Pactboard",
      content: String(entry.content || "").slice(0, 1900),
    };
    if (dryRun) {
      console.log("[dry-run] altinvite", entry.id, entry.content.slice(0, 120));
      return true;
    }
    return discordWebhookPost(webhookUrl, payload);
  }
  if (entry.kind === "verify") {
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
    return discordWebhookPost(webhookUrl, payload);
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
  return discordWebhookPost(webhookUrl, payload);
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

async function replyInChannel(cfg, channelId, messageId, content, dryRun) {
  if (dryRun) {
    console.log("[dry-run] reply:", content);
    return;
  }
  try {
    await discordApi(cfg, "POST", `/channels/${channelId}/messages`, {
      content,
      message_reference: { message_id: messageId },
    });
  } catch (err) {
    // Fallback: post without threading if reply perms / ref fail
    console.warn("Threaded reply failed, posting plain:", err.message || err);
    await discordApi(cfg, "POST", `/channels/${channelId}/messages`, { content });
  }
}

function asIdList(value) {
  if (Array.isArray(value)) {
    return value.map((v) => String(v || "").trim()).filter(Boolean);
  }
  return String(value || "")
    .split(/[,\s]+/)
    .map((v) => v.trim())
    .filter(Boolean);
}

function inviteChannelIds(cfg) {
  const ids = [];
  const seen = new Set();
  const push = (id) => {
    const s = String(id || "").trim();
    if (!s || seen.has(s)) return;
    seen.add(s);
    ids.push(s);
  };
  push(cfg.inviteChannelId);
  for (const id of asIdList(cfg.inviteChannelIds)) push(id);
  for (const id of asIdList(cfg._resolvedInviteChannelIds)) push(id);
  push(cfg.verifyChannelId);
  return ids;
}

/** Resolve inviteChannelNames / missing IDs against the guild channel list. */
async function resolveInviteChannels(cfg) {
  if (!botConfigured(cfg) || !cfg.guildId) return [];
  const wantNames = new Set(
    asIdList(cfg.inviteChannelNames).map((n) => n.toLowerCase().replace(/^#/, "")),
  );
  // Always try the Mercenary Pactboard channel by name if nothing else is set
  if (wantNames.size === 0) {
    wantNames.add("mercenary-pactboard");
    wantNames.add("get-verified");
  }
  let channels = [];
  try {
    channels = await discordApi(cfg, "GET", `/guilds/${cfg.guildId}/channels`);
  } catch (err) {
    console.error("Could not list guild channels for invite auto-resolve:", err.message || err);
    return [];
  }
  const resolved = [];
  const labels = [];
  for (const ch of channels || []) {
    // 0 = text, 5 = announcement
    if (ch.type !== 0 && ch.type !== 5) continue;
    const name = String(ch.name || "").toLowerCase();
    if (!wantNames.has(name)) continue;
    resolved.push(String(ch.id));
    labels.push(`#${ch.name} (${ch.id})`);
  }
  cfg._resolvedInviteChannelIds = resolved;
  if (labels.length) {
    console.log(`  auto-resolved invite channel(s): ${labels.join(", ")}`);
  } else if (wantNames.size) {
    console.warn(
      `  no guild channels matched inviteChannelNames: ${[...wantNames].join(", ")}`,
    );
  }
  return resolved;
}

async function handleInviteRequest(cfg, state, msg, channelId, altName) {
  const who = msg.author?.username || "Discord";
  const mention = msg.author?.id ? `<@${msg.author.id}>` : who;
  const id = `ginv-d-${msg.id}`;
  state.discordAltInvites = state.discordAltInvites || {};
  const displayName = String(altName).replace(/-/g, " ").replace(/\s+/g, " ").trim();
  state.discordAltInvites[id] = {
    id,
    altName: displayName,
    requester: who,
    note: `Discord - ${who}`,
    status: "open",
    created: Math.floor(Date.now() / 1000),
    discordUserId: msg.author?.id || "",
  };
  // Drop stale open invites (6h) so Atlas does not keep resurrecting old cards
  const OPEN_TTL = 6 * 3600;
  const HARD_TTL = 2 * 86400;
  const nowSec = Date.now() / 1000;
  for (const [k, row] of Object.entries(state.discordAltInvites)) {
    const age = nowSec - (row.created || 0);
    if (age > HARD_TTL || (row.status !== "done" && age > OPEN_TTL)) {
      delete state.discordAltInvites[k];
    }
  }

  const ping = cfg.invitePingRoleId ? `<@&${cfg.invitePingRoleId}> ` : "";
  const boardLine = `[Pactboard] Need guild invite for ${displayName} (from Discord:${who}) - /pact atlas`;
  const reply =
    `${ping}**Guild invite needed** for **${displayName}** (asked by ${mention}).\n` +
    `Pactboard → **Atlas** → **Invite**. Alt must be online to accept.`;

  await replyInChannel(cfg, channelId, msg.id, reply, cfg.dryRun);

  if (!cfg.dryRun && cfg.webhookUrl) {
    try {
      await postDiscord(
        cfg.webhookUrl,
        { id: `wh-${id}`, kind: "altinvite", content: boardLine },
        cfg.username,
        cfg.dryRun,
      );
    } catch (err) {
      console.warn("Invite webhook:", err.message || err);
    }
  }

  // Write InviteDrop.lua into Forever Interface/AddOns/Pactboard only.
  const addonDirs = findPactboardAddonDirs(cfg);
  const dropWrites = writeInviteDrop(addonDirs, state.discordAltInvites);
  if (!dropWrites) {
    const hint =
      "Bridge could not find Forever `Interface\\AddOns\\Pactboard`.\n" +
      "Set `wowDir` in companion/config.json to your Forever folder (the one that contains Interface\\AddOns), restart the bridge, then try again.";
    console.error(hint);
    try {
      await replyInChannel(
        cfg,
        channelId,
        msg.id,
        "⚠️ Pactboard Atlas sync is not configured on the bridge host yet (`wowDir` missing). Officers: set Forever path in companion/config.json and restart the bridge.",
        cfg.dryRun,
      );
    } catch {
      /* ignore */
    }
  }

  const luaPath = findSavedVariablesLua(cfg);
  if (luaPath) {
    writeDiscordAltInvites(luaPath, state.discordAltInvites);
  }
  console.log(`Alt invite requested: ${displayName} by ${who} · InviteDrop writes=${dropWrites}`);
  return true;
}

/** Parse !pact invite Name  OR  !invite Name */
function parseInviteCommand(content, prefix) {
  const raw = String(content || "").trim();
  const lower = raw.toLowerCase();
  let nameParts = null;
  if (lower.startsWith("!invite")) {
    nameParts = raw.slice("!invite".length).trim().split(/\s+/).filter(Boolean);
  } else if (lower.startsWith(prefix)) {
    const rest = raw.slice(prefix.length).trim();
    const parts = rest.split(/\s+/).filter(Boolean);
    if (parts[0] && parts[0].toLowerCase() === "invite") {
      nameParts = parts.slice(1);
    }
  }
  if (!nameParts) return null;
  if (nameParts.length === 0) return { altName: "", usage: true };
  // Keep spaces for Forever /ginvite; also accept hyphenated
  const altName = nameParts.join(" ").replace(/\s+/g, " ").trim();
  return { altName, usage: false };
}

async function pollBotChannels(cfg, state) {
  if (!botConfigured(cfg)) return { matched: 0, invites: 0, emptyContent: 0 };

  let matched = 0;
  let invites = 0;
  let emptyContent = 0;
  let humans = 0;
  const prefix = (cfg.verifyPrefix || "!pact").toLowerCase();
  state.handledMessageIds = state.handledMessageIds || {};

  for (const channelId of inviteChannelIds(cfg)) {
    let messages = [];
    try {
      messages = await discordApi(cfg, "GET", `/channels/${channelId}/messages?limit=40`);
    } catch (err) {
      console.error(`Channel poll ${channelId}:`, err.message || err);
      continue;
    }

    for (const msg of messages || []) {
      if (!msg?.id || state.handledMessageIds[msg.id]) continue;
      if (msg.author?.bot) continue;
      humans += 1;
      const content = String(msg.content || "").trim();
      if (!content) {
        emptyContent += 1;
        continue;
      }
      const lower = content.toLowerCase();

      // !pact invite Character Name  OR  !invite Character Name
      const inviteCmd = parseInviteCommand(content, prefix);
      if (inviteCmd) {
        console.log(`  saw invite cmd from ${msg.author?.username}: ${content.slice(0, 80)}`);
        if (inviteCmd.usage || !inviteCmd.altName) {
          try {
            await replyInChannel(
              cfg,
              channelId,
              msg.id,
              "Usage: `!pact invite CharacterName` (or `!invite CharacterName`).",
              cfg.dryRun,
            );
          } catch (err) {
            console.error("Reply failed:", err.message || err);
          }
          state.handledMessageIds[msg.id] = Date.now();
          continue;
        }
        try {
          await handleInviteRequest(cfg, state, msg, channelId, inviteCmd.altName);
          state.handledMessageIds[msg.id] = Date.now();
          invites += 1;
        } catch (err) {
          console.error("Invite request failed:", err.message || err);
          try {
            await replyInChannel(
              cfg,
              channelId,
              msg.id,
              "Could not post the invite request. Check bot **Send Messages** in this channel.",
              cfg.dryRun,
            );
            state.handledMessageIds[msg.id] = Date.now();
          } catch (_) {}
        }
        continue;
      }

      if (!lower.startsWith(prefix)) continue;
      console.log(`  saw !pact from ${msg.author?.username}: ${content.slice(0, 80)}`);

      const rest = content.slice(prefix.length).trim();
      const parts = rest.split(/\s+/).filter(Boolean);

      // Only run verify matching in the verify channel (avoid treating invite channel as codes)
      if (channelId !== String(cfg.verifyChannelId || "").trim()) {
        continue;
      }

      // !pact Name CODE          (preferred — Name may be Bald-Templar)
      // !pact Bald Templar CODE  (spaced Forever names; last token is the code)
      // !pact CODE               (legacy queue-based)
      let shortName = null;
      let code = null;
      if (parts.length >= 2) {
        code = parts[parts.length - 1].toUpperCase();
        shortName = normalizeVerifyName(parts.slice(0, -1).join(" "));
      } else if (parts.length === 1) {
        code = parts[0].toUpperCase();
        const pending = state.pendingVerifies || {};
        const row = pending[code];
        if (row) shortName = normalizeVerifyName(row.short);
      }

      if (!code || !shortName) {
        try {
          await replyInChannel(
            cfg,
            channelId,
            msg.id,
            "Usage:\n`!pact CharacterName CODE` — Discord verify\n`!pact invite CharacterName` — need a guild invite for an alt",
            cfg.dryRun,
          );
        } catch (err) {
          console.error("Reply failed:", err.message || err);
        }
        state.handledMessageIds[msg.id] = Date.now();
        continue;
      }

      if (!codeValid(cfg, shortName, code)) {
        console.warn(`Bad code for ${shortName}: ${code} (check verifySecret matches Lead)`);
        try {
          await replyInChannel(
            cfg,
            channelId,
            msg.id,
            `Code for **${shortName}** is invalid or expired. Run \`/pact verify\` again in-game and paste the new line.`,
            cfg.dryRun,
          );
        } catch (err) {
          console.error("Reply failed:", err.message || err);
        }
        state.handledMessageIds[msg.id] = Date.now();
        continue;
      }

      try {
        await applyRoles(cfg, msg.author.id, cfg.dryRun);
        const reply = `Verified **${shortName}** ↔ <@${msg.author.id}>. Welcome to Mercenary Pact.\nIn game: \`/pact verified\` so officers can promote you to **Sworn Blade**.`;
        await replyInChannel(cfg, channelId, msg.id, reply, cfg.dryRun);
        state.handledMessageIds[msg.id] = Date.now();
        if (state.pendingVerifies) delete state.pendingVerifies[code];
        matched += 1;
        console.log(`Verified ${shortName} → Discord ${msg.author.username} (${msg.author.id})`);
      } catch (err) {
        console.error("Verify failed:", err.message || err);
        try {
          await replyInChannel(
            cfg,
            channelId,
            msg.id,
            "Could not assign roles. An officer must put the bot role **above** Mercenary Pact + Pending Verify, and give the bot **Manage Roles**.",
            cfg.dryRun,
          );
          state.handledMessageIds[msg.id] = Date.now();
        } catch (replyErr) {
          console.error("Reply failed:", replyErr.message || replyErr);
        }
      }
    }
  }

  if (humans > 0 && emptyContent === humans && !state._warnedEmptyContent) {
    state._warnedEmptyContent = true;
    console.error(
      "Discord returns EMPTY message content. Enable Privileged Gateway Intent → MESSAGE CONTENT INTENT",
    );
    console.error(
      "  https://discord.com/developers/applications → your bot → Bot → Privileged Gateway Intents → Message Content Intent ON",
    );
  }

  for (const [id, at] of Object.entries(state.handledMessageIds)) {
    if (Date.now() - at > 7 * 86400000) delete state.handledMessageIds[id];
  }
  return { matched, invites, emptyContent, humans };
}

async function tick(cfg, state) {
  const luaPath = findSavedVariablesLua(cfg);
  let queue = [];
  let svWebhook = "";
  if (luaPath) {
    const lua = fs.readFileSync(luaPath, "utf8");
    ({ queue, webhook: svWebhook } = parseDiscordQueue(lua));
    await ingestVerifyQueue(cfg, state, queue);
  }
  const webhookUrl = cfg.webhookUrl || svWebhook;

  let posted = 0;
  let tickOk = true;
  let tickDetail = "";
  if (webhookUrl) {
    state.sent = state.sent || {};
    // Honor Discord rate limits — a big SV queue was hammering the webhook (429s).
    if (state._webhookCooldownUntil && Date.now() < state._webhookCooldownUntil) {
      tickDetail = `webhook cooldown ${Math.ceil((state._webhookCooldownUntil - Date.now()) / 1000)}s`;
    } else {
      const ordered = [...queue].reverse();
      const maxPerTick = Math.max(1, Number(cfg.webhookMaxPerTick) || 2);
      for (const entry of ordered) {
        if (posted >= maxPerTick) break;
        if (state.sent[entry.id]) continue;
        try {
          await postDiscord(webhookUrl, entry, cfg.username, cfg.dryRun);
          state.sent[entry.id] = Date.now();
          posted += 1;
          await new Promise((r) => setTimeout(r, Number(cfg.webhookGapMs) || 1200));
        } catch (err) {
          if (err && err.retryAfterSec != null) {
            const waitMs = Math.ceil((Number(err.retryAfterSec) + 0.25) * 1000);
            state._webhookCooldownUntil = Date.now() + waitMs;
            console.warn(`Webhook rate limited — pausing ${Math.ceil(waitMs / 1000)}s (queue ${queue.length})`);
          } else {
            console.error("Post failed:", err.message || err);
          }
          tickOk = false;
          tickDetail = String(err.message || err).slice(0, 80);
          break;
        }
      }
    }
    const ids = new Set(queue.map((e) => e.id));
    for (const id of Object.keys(state.sent)) {
      if (!ids.has(id) && Date.now() - state.sent[id] > 7 * 86400000) {
        delete state.sent[id];
      }
    }
  } else if (!botConfigured(cfg) && !webhookUrl) {
    tickOk = false;
    tickDetail = "Set botToken and/or webhookUrl in config.json";
    if (luaPath) {
      writeCompanionHeartbeat(luaPath, {
        at: Math.floor(Date.now() / 1000),
        bot: false,
        ok: false,
        secretFp: secretFingerprint(cfg.verifySecret),
        botName: "",
        lastPoll: 0,
        detail: tickDetail,
      });
    }
    return { ok: false, reason: tickDetail };
  } else if (!luaPath && botConfigured(cfg)) {
    // Verify-only mode: no wowDir needed — every member verifies via !pact Name CODE
  }

  let verified = 0;
  let inviteReqs = 0;
  let lastPoll = state._lastVerifyPollAt || 0;
  if (botConfigured(cfg)) {
    try {
      const result = await pollBotChannels(cfg, state);
      verified = result.matched || 0;
      inviteReqs = result.invites || 0;
      lastPoll = Math.floor(Date.now() / 1000);
      state._lastVerifyPollAt = lastPoll;
      if (result.emptyContent > 0 && result.humans > 0 && result.emptyContent === result.humans) {
        tickOk = false;
        tickDetail = "Message Content Intent OFF (empty Discord content)";
      }
    } catch (err) {
      console.error("Bot channel poll failed:", err.message || err);
      tickOk = false;
      tickDetail = String(err.message || err).slice(0, 80);
      if (String(err.message || "").includes("403") || String(err.message || "").includes("50001")) {
        console.error("  Bot cannot see the channel — invite it and allow View Channel + Read Message History.");
      }
    }
  }

  if (luaPath) {
    writeCompanionHeartbeat(luaPath, {
      at: Math.floor(Date.now() / 1000),
      bot: botConfigured(cfg),
      ok: tickOk,
      secretFp: secretFingerprint(cfg.verifySecret),
      botName: state._botUsername || "",
      lastPoll,
      detail: tickDetail,
    });
    if (state.discordAltInvites) {
      writeDiscordAltInvites(luaPath, state.discordAltInvites);
    }
  }

  // Prune stale open invites so InviteDrop stops re-seeding old Atlas cards
  let invitesPruned = false;
  if (state.discordAltInvites) {
    const OPEN_TTL = 6 * 3600;
    const HARD_TTL = 2 * 86400;
    const nowSec = Date.now() / 1000;
    for (const [k, row] of Object.entries(state.discordAltInvites)) {
      const age = nowSec - (row.created || 0);
      if (age > HARD_TTL || ((row.status || "open") !== "done" && age > OPEN_TTL)) {
        delete state.discordAltInvites[k];
        invitesPruned = true;
      }
    }
    if (invitesPruned) {
      console.log("  Pruned stale discordAltInvites from bridge state");
    }
  }

  // Keep InviteDrop.lua fresh (cached addon dirs — avoid registry scan every poll).
  const openInvites = Object.fromEntries(
    Object.entries(state.discordAltInvites || {}).filter(([, row]) => row && row.status !== "done"),
  );
  const openCount = Object.keys(openInvites).length;
  if (inviteReqs > 0 || openCount > 0 || invitesPruned) {
    if (!cfg._addonDirsCache || Date.now() - (cfg._addonDirsCacheAt || 0) > 60000) {
      cfg._addonDirsCache = findPactboardAddonDirs(cfg);
      cfg._addonDirsCacheAt = Date.now();
    }
    // Rewrite even when empty after prune so old cards leave the AddOns file
    writeInviteDrop(cfg._addonDirsCache, openInvites, { forceLog: inviteReqs > 0 || invitesPruned });
  }

  saveJson(STATE_PATH, state);
  return { ok: true, luaPath, queued: queue.length, posted, verified, invites: inviteReqs };
}

function configFieldStatus(cfg) {
  const need = ["botToken", "guildId", "verifyChannelId", "memberRoleId"];
  return need.map((k) => {
    const v = cfg[k];
    const ok = !!(v && String(v).trim() && !String(v).includes("YOUR_") && v !== "ID/TOKEN");
    return { key: k, ok, preview: ok ? `${String(v).slice(0, 6)}…` : "(empty)" };
  });
}

async function main() {
  console.log(`  config file: ${CONFIG_PATH}`);
  if (!fs.existsSync(CONFIG_PATH)) {
    console.error("Missing config.json in that folder.");
    console.error("  copy config.example.json config.json");
    console.error("  then put your real botToken / guildId / etc in config.json (Notepad)");
    process.exit(1);
  }
  // Catch accidental config.json.txt from Notepad
  const txtMistake = path.join(__dirname, "config.json.txt");
  if (fs.existsSync(txtMistake) && !fs.statSync(CONFIG_PATH).size) {
    console.error("Found config.json.txt — Notepad may have saved the wrong name. Rename it to config.json");
  }
  let cfg;
  try {
    cfg = loadJson(CONFIG_PATH, DEFAULTS);
  } catch (err) {
    console.error("config.json is not valid JSON:", err.message || err);
    process.exit(1);
  }
  const state = loadJson(STATE_PATH, {
    sent: {},
    pendingVerifies: {},
    handledMessageIds: {},
    discordAltInvites: {},
  });
  const once = process.argv.includes("--once");
  console.log("Pactboard Discord bridge" + (once ? " (once)" : " running"));
  console.log(`  poll ${cfg.pollMs}ms · dryRun=${!!cfg.dryRun}`);
  if (cfg.webhookUrl) console.log("  webhook: (from config.json)");
  else console.log("  webhook: (will use in-game /pact bridge <url> if set)");
  if (cfg.wowDir) console.log(`  wowDir: ${cfg.wowDir}`);
  const addonDirs = findPactboardAddonDirs(cfg);
  if (addonDirs.length) {
    console.log("  Atlas InviteDrop target(s) [Forever AddOns]:");
    for (const d of addonDirs) console.log(`    ${d}`);
  } else {
    console.error("============================================================");
    console.error("  Atlas sync OFF: Forever AddOns/Pactboard not found.");
    console.error("  Edit companion/config.json and set:");
    console.error('    "wowDir": "C:\\\\Program Files (x86)\\\\World of Warcraft\\\\_forever_"');
    console.error("  Then restart this bridge.");
    console.error("============================================================");
  }
  if (botConfigured(cfg)) {
    console.log("  verify bot: ON");
    console.log("    !pact Name CODE     - Discord verify");
    console.log("    !pact invite Name   - alt guild invite (also !invite Name)");
    console.log(`  verifySecret: ${(cfg.verifySecret || "MercPactVerify").slice(0, 4)}…`);
    if (cfg.inviteChannelId) console.log(`  inviteChannelId: ${cfg.inviteChannelId}`);
    try {
      const me = await discordApi(cfg, "GET", "/users/@me");
      console.log(`  token OK · logged in as ${me.username}#${me.discriminator || "0"} (${me.id})`);
      state._botUsername = me.username || "";
      console.log(`  secret fingerprint: ${secretFingerprint(cfg.verifySecret)} (must match in-game Settings)`);
      await resolveInviteChannels(cfg);
      console.log(`  listening in channel(s): ${inviteChannelIds(cfg).join(", ") || "(none)"}`);
      startGatewayPresence(cfg);
    } catch (err) {
      console.error("  bot token FAILED:", err.message || err);
      console.error("  Fix: Discord Developer Portal → Bot → Reset Token → paste into config.json botToken");
    }
  } else {
    console.error("  verify bot: OFF");
    console.error("  config.json is missing required fields:");
    for (const row of configFieldStatus(cfg)) {
      console.error(`    ${row.key}: ${row.ok ? "ok " + row.preview : "MISSING"}`);
    }
    console.error(`  Edit THIS file in Notepad: ${CONFIG_PATH}`);
    console.error("  Save as config.json (not .txt), then restart: node pactboard-bridge.mjs");
  }

  const loop = async () => {
    try {
      const result = await tick(cfg, state);
      if (!result.ok) {
        console.warn(result.reason);
      } else if (result.posted > 0 || result.verified > 0 || result.invites > 0) {
        console.log(
          `Posted ${result.posted} · verified ${result.verified} · invites ${result.invites || 0} · queue ${result.queued} · ${result.luaPath}`,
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
