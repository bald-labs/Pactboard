import assert from "node:assert/strict";
import { parsePactCommand } from "./bot-commands.mjs";
import {
  parseRosterBody,
  parseRosterDropFile,
  formatRosterList,
  formatWho,
} from "./roster-format.mjs";

let failed = 0;
function test(name, fn) {
  try {
    fn();
    console.log(`  ok  ${name}`);
  } catch (err) {
    failed += 1;
    console.error(`  FAIL ${name}: ${err.message}`);
  }
}

console.log("roster-format");

const body = [
  "Bald Templar\t60\tWARRIOR\tGuild Master\t1\tStormwind\tWeaponsmith\t1\tNist,Magus",
  "Nist\t60\tMAGE\tOfficer\t0\tIronforge\tEnchanter\t1\t",
  "Zephyst Skywalker\t55\tHUNTER\tMember\t1\tStranglethorn\t\t0\t",
].join("\n");

test("parse body rows", () => {
  const m = parseRosterBody(body);
  assert.equal(m.length, 3);
  assert.equal(m[0].name, "Bald Templar");
  assert.equal(m[0].online, true);
  assert.deepEqual(m[0].alts, ["Nist", "Magus"]);
  assert.equal(m[1].online, false);
});

test("parse drop file long-string", () => {
  const file = [
    "PactboardRosterDropAt = 1000",
    'PactboardRosterGuild = "Mercenary Pact"',
    "PactboardRosterBody = [=[" + body + "]=]",
  ].join("\n");
  const snap = parseRosterDropFile(file);
  assert.equal(snap.at, 1000);
  assert.equal(snap.guild, "Mercenary Pact");
  assert.equal(snap.members.length, 3);
});

test("parse drop file quoted escapes", () => {
  const esc = body.replace(/\n/g, "\\n").replace(/\t/g, "\\t");
  const file = [
    "PactboardRosterDropAt = 2000",
    'PactboardRosterGuild = "Mercenary Pact"',
    `PactboardRosterBody = "${esc}"`,
  ].join("\n");
  const snap = parseRosterDropFile(file);
  assert.equal(snap.members.length, 3);
  assert.equal(snap.members[0].name, "Bald Templar");
});

test("format online list", () => {
  const snap = { at: Math.floor(Date.now() / 1000) - 30, guild: "Mercenary Pact", members: parseRosterBody(body) };
  const text = formatRosterList(snap, "online");
  assert.match(text, /2 online \/ 3 total/);
  assert.match(text, /Bald Templar/);
  assert.match(text, /Zephyst/);
  assert.doesNotMatch(text, /\*\*Nist\*\*/);
});

test("format who", () => {
  const snap = { at: Math.floor(Date.now() / 1000), guild: "G", members: parseRosterBody(body) };
  const text = formatWho(snap, "bald templar");
  assert.match(text, /Guild Master/);
  assert.match(text, /Weaponsmith/);
  assert.match(text, /Alts: Nist, Magus/);
});

test("command aliases", () => {
  assert.equal(parsePactCommand("!pact roster").type, "roster");
  assert.equal(parsePactCommand("!pact roster all").mode, "all");
  assert.equal(parsePactCommand("!roster").type, "roster");
  assert.equal(parsePactCommand("!pact who Bald Magus").query, "Bald Magus");
  assert.equal(parsePactCommand("!who Nist").query, "Nist");
});

console.log(failed ? `\n${failed} failed` : "\nAll passed");
process.exit(failed ? 1 : 0);
