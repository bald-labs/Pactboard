/**
 * Discord !pact command parser + helpers (pure — unit-testable).
 * Keep in sync with companion/pactboard-bridge.mjs usage.
 */

export const HELP_TEXT = [
  "**Pactboard bot commands**",
  "`!pact help` — this list",
  "`!pact status` — bridge / Atlas sync health",
  "`!pact roster` — guild roster (online by default; `all` for everyone)",
  "`!pact who Name` — look up a character (rank, class, specialty, alts)",
  "`!pact CharacterName CODE` — Discord verify (from `/pact verify` in game)",
  "`!pact invite CharacterName` — queue a guild invite on Atlas (also `!invite Name`)",
  "`!pact invites` — list open invite requests",
  "`!pact cancel CharacterName` — dismiss an open invite (also `!pact done Name`)",
  "`!pact clear` — dismiss every open invite request",
  "",
  "Roster comes from the in-game guild list (bridge host running Pactboard). No second signup.",
].join("\n");

const CMD_ALIASES = {
  help: "help",
  commands: "help",
  "?": "help",
  status: "status",
  ping: "status",
  health: "status",
  roster: "roster",
  who: "who",
  invite: "invite",
  inv: "invite",
  invites: "invites",
  queue: "invites",
  list: "invites",
  cancel: "cancel",
  done: "cancel",
  clear: "clear",
  wipe: "clear",
  verify: "verify-help",
};

/**
 * @returns {null | { type: string, [key: string]: any }}
 * null = not a Pactboard command
 */
export function parsePactCommand(content, prefix = "!pact") {
  const raw = String(content || "").trim();
  if (!raw) return null;
  const lower = raw.toLowerCase();
  const pref = String(prefix || "!pact").toLowerCase();

  // Bare !invite Name
  if (lower === "!invite" || lower.startsWith("!invite ")) {
    const altName = raw.slice("!invite".length).trim().replace(/\s+/g, " ");
    if (!altName) return { type: "invite", usage: true };
    return { type: "invite", altName };
  }

  // Bare !verify Name CODE (alias)
  if (lower === "!verify" || lower.startsWith("!verify ")) {
    const rest = raw.slice("!verify".length).trim();
    const parts = rest.split(/\s+/).filter(Boolean);
    if (parts.length === 0) return { type: "verify-help" };
    return { type: "verify", parts };
  }

  // Bare !roster / !who (Guildlume-style shortcuts)
  if (lower === "!roster" || lower.startsWith("!roster ")) {
    const mode = (raw.slice("!roster".length).trim().split(/\s+/)[0] || "online").toLowerCase();
    return { type: "roster", mode: mode === "all" || mode === "full" ? "all" : "online" };
  }
  if (lower === "!who" || lower.startsWith("!who ")) {
    const query = raw.slice("!who".length).trim();
    if (!query) return { type: "who", usage: true };
    return { type: "who", query };
  }

  if (!lower.startsWith(pref)) return null;

  // Allow "!pact" / "!pact " → help
  const rest = raw.slice(pref.length).trim();
  if (!rest) return { type: "help" };

  const parts = rest.split(/\s+/).filter(Boolean);
  const head = parts[0].toLowerCase();

  if (CMD_ALIASES[head]) {
    const type = CMD_ALIASES[head];
    if (type === "invite") {
      const altName = parts.slice(1).join(" ").replace(/\s+/g, " ").trim();
      if (!altName) return { type: "invite", usage: true };
      return { type: "invite", altName };
    }
    if (type === "cancel") {
      const altName = parts.slice(1).join(" ").replace(/\s+/g, " ").trim();
      if (!altName) return { type: "cancel", usage: true };
      return { type: "cancel", altName };
    }
    if (type === "who") {
      const query = parts.slice(1).join(" ").replace(/\s+/g, " ").trim();
      if (!query) return { type: "who", usage: true };
      return { type: "who", query };
    }
    if (type === "roster") {
      const mode = (parts[1] || "online").toLowerCase();
      return { type: "roster", mode: mode === "all" || mode === "full" ? "all" : "online" };
    }
    return { type };
  }

  // Default: character verify — Name CODE (name may include spaces)
  return { type: "verify", parts };
}

/** Forever-friendly character name check. */
export function validateAltName(raw) {
  let n = String(raw || "")
    .replace(/-/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  // Strip accidental quotes / backticks from Discord paste
  n = n.replace(/^[`"'“”]+/, "").replace(/[`"'“”]+$/, "").trim();
  if (n.length < 2) {
    return { ok: false, reason: "Name is too short." };
  }
  if (n.length > 24) {
    return { ok: false, reason: "Name is too long (max 24)." };
  }
  if (!/^[A-Za-z][A-Za-z0-9 ']*$/.test(n)) {
    return {
      ok: false,
      reason: "Use letters/spaces only (e.g. `Bald Magus` or `Bald-Magus`).",
    };
  }
  return { ok: true, displayName: n };
}

export function nameKey(name) {
  return String(name || "")
    .toLowerCase()
    .replace(/-/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export function formatOpenInvites(invites, nowSec = Math.floor(Date.now() / 1000)) {
  const open = Object.entries(invites || {})
    .filter(([, row]) => row && row.status !== "done")
    .sort((a, b) => (Number(b[1].created) || 0) - (Number(a[1].created) || 0));
  if (!open.length) {
    return "No open alt invite requests. Queue one with `!pact invite CharacterName`.";
  }
  const lines = [`**Open Atlas invites (${open.length}):**`];
  for (const [, row] of open.slice(0, 12)) {
    const age = Math.max(0, nowSec - (Number(row.created) || nowSec));
    const ago =
      age < 60 ? `${age}s` : age < 3600 ? `${Math.floor(age / 60)}m` : `${Math.floor(age / 3600)}h`;
    lines.push(
      `• **${row.altName}** — asked by ${row.requester || "?"} · ${ago} ago`,
    );
  }
  if (open.length > 12) lines.push(`…and ${open.length - 12} more`);
  lines.push("Cancel: `!pact cancel Name` · Clear all: `!pact clear`");
  return lines.join("\n");
}

export function formatStatus({
  botOk,
  addonDirs = [],
  openCount = 0,
  lastPoll = 0,
  detail = "",
  botName = "",
} = {}) {
  const lines = ["**Pactboard bridge status**"];
  lines.push(`Bot: ${botOk ? "online" : "offline"}${botName ? ` (${botName})` : ""}`);
  if (addonDirs.length) {
    lines.push(`Atlas sync: **ON** (${addonDirs.length} AddOns folder${addonDirs.length > 1 ? "s" : ""})`);
  } else {
    lines.push("Atlas sync: **OFF** — set `wowDir` in companion/config.json and restart the bridge");
  }
  lines.push(`Open invites: **${openCount}**`);
  if (lastPoll) {
    const age = Math.max(0, Math.floor(Date.now() / 1000) - Number(lastPoll));
    lines.push(`Last channel poll: ${age < 60 ? `${age}s` : `${Math.floor(age / 60)}m`} ago`);
  }
  if (detail) lines.push(`Detail: ${detail}`);
  return lines.join("\n");
}
