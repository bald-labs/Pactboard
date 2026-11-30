/**
 * Parse + format guild roster snapshots for Discord (!pact roster / who).
 * Body lines are tab-separated:
 * name, level, class, rank, online(0|1), zone, tags, discordLinked(0|1), alts
 */

import { nameKey } from "./bot-commands.mjs";

export function parseRosterBody(body) {
  const members = [];
  for (const line of String(body || "").split(/\r?\n/)) {
    if (!line.trim()) continue;
    const p = line.split("\t");
    if (!p[0]) continue;
    members.push({
      name: p[0],
      level: Number(p[1]) || 0,
      class: p[2] || "",
      rank: p[3] || "",
      online: p[4] === "1",
      zone: p[5] || "",
      tags: p[6] || "",
      discord: p[7] === "1",
      alts: (p[8] || "")
        .split(",")
        .map((s) => s.trim())
        .filter(Boolean),
    });
  }
  return members;
}

/** Parse RosterDrop.lua text (or SV body string). */
export function parseRosterDropFile(text) {
  const src = String(text || "");
  const at = Number(src.match(/PactboardRosterDropAt\s*=\s*(\d+)/)?.[1]) || 0;
  const guild = src.match(/PactboardRosterGuild\s*=\s*"([^"]*)"/)?.[1] || "";
  let body = "";
  // Lua long string: [=[ ... ]=]  (also accept [[ ... ]])
  const long =
    src.match(/PactboardRosterBody\s*=\s*\[=\[([\s\S]*?)\]=\]/) ||
    src.match(/PactboardRosterBody\s*=\s*\[\[([\s\S]*?)\]\]/);
  if (long) body = long[1];
  else {
    const quoted = src.match(/PactboardRosterBody\s*=\s*"((?:\\.|[^"\\])*)"/);
    if (quoted) {
      body = quoted[1]
        .replace(/\\n/g, "\n")
        .replace(/\\t/g, "\t")
        .replace(/\\"/g, '"')
        .replace(/\\\\/g, "\\");
    }
  }
  // SV shape: ["body"] = "..."
  if (!body) {
    const sv = src.match(/\["body"\]\s*=\s*"((?:\\.|[^"\\])*)"/);
    if (sv) {
      body = sv[1]
        .replace(/\\n/g, "\n")
        .replace(/\\t/g, "\t")
        .replace(/\\"/g, '"')
        .replace(/\\\\/g, "\\");
    }
  }
  const members = parseRosterBody(body);
  return { at, guild, members };
}

const CLASS_SHORT = {
  WARRIOR: "War",
  PALADIN: "Pal",
  HUNTER: "Hun",
  ROGUE: "Rog",
  PRIEST: "Pri",
  SHAMAN: "Sha",
  MAGE: "Mag",
  WARLOCK: "Lock",
  DRUID: "Dru",
  DEATHKNIGHT: "DK",
  MONK: "Mnk",
  DEMONHUNTER: "DH",
  EVOKER: "Evo",
};

function classLabel(cl) {
  const u = String(cl || "").toUpperCase();
  return CLASS_SHORT[u] || cl || "?";
}

function ago(at, nowSec = Math.floor(Date.now() / 1000)) {
  if (!at) return "unknown age";
  const age = Math.max(0, nowSec - Number(at));
  if (age < 60) return `${age}s ago`;
  if (age < 3600) return `${Math.floor(age / 60)}m ago`;
  return `${Math.floor(age / 3600)}h ago`;
}

export function formatRosterList(snapshot, mode = "online") {
  const members = snapshot?.members || [];
  if (!members.length) {
    return [
      "No guild roster snapshot yet.",
      "**On the bridge host PC (same machine as Forever):**",
      "1. Log a guild character in Forever",
      "2. `/pact roster push`",
      "3. Wait for the chat line, then `/reload`",
      "4. Try `!pact roster` again",
      "",
      "Step 3 matters: Forever only writes SavedVariables on reload/logout.",
    ].join("\n");
  }
  const online = members.filter((m) => m.online);
  const guild = snapshot.guild || "Guild";
  const wantOnline = mode !== "all";
  const list = (wantOnline ? online : [...members].sort((a, b) => a.name.localeCompare(b.name))).slice(
    0,
    wantOnline ? 40 : 35,
  );
  const lines = [
    `**${guild} roster** — ${online.length} online / ${members.length} total · updated ${ago(snapshot.at)}`,
  ];
  if (!list.length) {
    lines.push(wantOnline ? "Nobody online right now." : "(empty)");
  } else {
    for (const m of list) {
      const bit = [
        m.online ? "🟢" : "⚫",
        `**${m.name}**`,
        m.level ? `L${m.level}` : null,
        classLabel(m.class),
        m.rank || null,
        m.tags ? `· ${m.tags}` : null,
      ]
        .filter(Boolean)
        .join(" ");
      lines.push(bit);
    }
    const shown = list.length;
    const total = wantOnline ? online.length : members.length;
    if (total > shown) lines.push(`…and ${total - shown} more`);
  }
  lines.push("`!pact who Name` · `!pact roster all` · `!pact roster online`");
  let text = lines.join("\n");
  if (text.length > 1900) text = text.slice(0, 1890) + "\n…";
  return text;
}

export function formatWho(snapshot, query) {
  const members = snapshot?.members || [];
  if (!members.length) {
    return "No roster snapshot yet. Bridge host: open Pactboard in Forever or `/pact roster push`.";
  }
  const q = nameKey(query);
  if (!q) return "Usage: `!pact who CharacterName`";
  let hit =
    members.find((m) => nameKey(m.name) === q) ||
    members.find((m) => nameKey(m.name).includes(q)) ||
    members.find((m) => (m.alts || []).some((a) => nameKey(a) === q || nameKey(a).includes(q)));
  if (!hit) {
    return `No match for **${query}** on the guild roster (${members.length} names).`;
  }
  const lines = [
    `**${hit.name}** ${hit.online ? "🟢 online" : "⚫ offline"}`,
    [hit.level ? `Level ${hit.level}` : null, hit.class || null, hit.rank || null]
      .filter(Boolean)
      .join(" · "),
  ];
  if (hit.zone) lines.push(`Zone: ${hit.zone}`);
  if (hit.tags) lines.push(`Specialty: ${hit.tags}`);
  if (hit.alts?.length) lines.push(`Alts: ${hit.alts.join(", ")}`);
  lines.push(`Discord linked (Atlas): ${hit.discord ? "yes" : "no"}`);
  lines.push(`Roster snapshot: ${ago(snapshot.at)}`);
  return lines.join("\n");
}
