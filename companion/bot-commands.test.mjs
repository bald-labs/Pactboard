/**
 * Stress tests for Discord bot command parsing + helpers.
 * Run: node companion/bot-commands.test.mjs
 */
import assert from "node:assert/strict";
import {
  parsePactCommand,
  validateAltName,
  nameKey,
  formatOpenInvites,
  formatStatus,
  HELP_TEXT,
} from "./bot-commands.mjs";

let failed = 0;
function test(name, fn) {
  try {
    fn();
    console.log(`  ok  ${name}`);
  } catch (err) {
    failed += 1;
    console.error(`  FAIL ${name}`);
    console.error(`       ${err.message}`);
  }
}

console.log("bot-commands");

test("help aliases", () => {
  assert.equal(parsePactCommand("!pact").type, "help");
  assert.equal(parsePactCommand("!pact help").type, "help");
  assert.equal(parsePactCommand("!pact commands").type, "help");
  assert.equal(parsePactCommand("!pact ?").type, "help");
});

test("status aliases", () => {
  assert.equal(parsePactCommand("!pact status").type, "status");
  assert.equal(parsePactCommand("!pact ping").type, "status");
  assert.equal(parsePactCommand("!pact health").type, "status");
});

test("invite with spaced Forever name", () => {
  const c = parsePactCommand("!pact invite Bald Magus");
  assert.equal(c.type, "invite");
  assert.equal(c.altName, "Bald Magus");
});

test("invite hyphenated", () => {
  const c = parsePactCommand("!pact invite Bald-Magus");
  assert.equal(c.type, "invite");
  assert.equal(c.altName, "Bald-Magus");
});

test("!invite shorthand", () => {
  const c = parsePactCommand("!invite Zephyst Skywalker");
  assert.equal(c.type, "invite");
  assert.equal(c.altName, "Zephyst Skywalker");
});

test("invite usage when missing name", () => {
  assert.equal(parsePactCommand("!pact invite").usage, true);
  assert.equal(parsePactCommand("!invite").usage, true);
});

test("cancel / done / clear", () => {
  assert.equal(parsePactCommand("!pact cancel Test").type, "cancel");
  assert.equal(parsePactCommand("!pact cancel Test").altName, "Test");
  assert.equal(parsePactCommand("!pact done bald").type, "cancel");
  assert.equal(parsePactCommand("!pact clear").type, "clear");
  assert.equal(parsePactCommand("!pact wipe").type, "clear");
});

test("invites list", () => {
  assert.equal(parsePactCommand("!pact invites").type, "invites");
  assert.equal(parsePactCommand("!pact queue").type, "invites");
});

test("verify Name CODE", () => {
  const c = parsePactCommand("!pact Bald-Templar AB12CD");
  assert.equal(c.type, "verify");
  assert.deepEqual(c.parts, ["Bald-Templar", "AB12CD"]);
});

test("verify spaced name CODE", () => {
  const c = parsePactCommand("!pact Bald Templar AB12CD");
  assert.equal(c.type, "verify");
  assert.deepEqual(c.parts, ["Bald", "Templar", "AB12CD"]);
});

test("!verify alias", () => {
  const c = parsePactCommand("!verify Bald-Templar AB12CD");
  assert.equal(c.type, "verify");
});

test("non-commands return null", () => {
  assert.equal(parsePactCommand("hello world"), null);
  assert.equal(parsePactCommand("!other stuff"), null);
});

test("validateAltName accepts Forever names", () => {
  assert.equal(validateAltName("Bald Magus").ok, true);
  assert.equal(validateAltName("Bald-Magus").displayName, "Bald Magus");
  assert.equal(validateAltName("x").ok, false);
  assert.equal(validateAltName("!!!").ok, false);
});

test("nameKey folds hyphen/space", () => {
  assert.equal(nameKey("Bald-Magus"), nameKey("Bald Magus"));
});

test("formatOpenInvites empty + filled", () => {
  assert.match(formatOpenInvites({}), /No open/);
  const text = formatOpenInvites({
    a: { altName: "Test", requester: "gezro82", status: "open", created: Math.floor(Date.now() / 1000) - 90 },
  });
  assert.match(text, /Test/);
  assert.match(text, /gezro82/);
});

test("formatStatus shows Atlas OFF without dirs", () => {
  assert.match(formatStatus({ botOk: true, addonDirs: [] }), /Atlas sync: \*\*OFF\*\*/);
  assert.match(formatStatus({ botOk: true, addonDirs: ["/x"] }), /Atlas sync: \*\*ON\*\*/);
});

test("HELP_TEXT covers new commands", () => {
  assert.match(HELP_TEXT, /!pact help/);
  assert.match(HELP_TEXT, /!pact status/);
  assert.match(HELP_TEXT, /!pact cancel/);
  assert.match(HELP_TEXT, /!pact clear/);
});

// Verify code algorithm parity (inline — matches bridge)
const VERIFY_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
function normalizeVerifyName(shortName) {
  return String(shortName || "").trim().replace(/\s+/g, "-");
}
function makeVerifyCode(secret, shortName, day) {
  const name = normalizeVerifyName(shortName);
  const s = `${String(secret || "MercPactVerify")}|${name}|${day}`.toUpperCase();
  let h = 0;
  for (let i = 0; i < s.length; i++) h = (h * 33 + s.charCodeAt(i)) % 2147483647;
  let out = "";
  for (let i = 0; i < 6; i++) {
    out += VERIFY_ALPHABET[h % VERIFY_ALPHABET.length];
    h = Math.floor(h / VERIFY_ALPHABET.length);
    if (h < 1) h = (h + 2147483647) % 2147483647;
  }
  return out;
}

test("verify code stable for space vs hyphen names", () => {
  const day = Math.floor(Date.now() / 86400000);
  const a = makeVerifyCode("MercPactVerify", "Bald Templar", day);
  const b = makeVerifyCode("MercPactVerify", "Bald-Templar", day);
  assert.equal(a, b);
  assert.equal(a.length, 6);
});

test("InviteDrop body parse shape (JS mirror)", () => {
  const body = [
    "PactboardInviteDropAt = 100",
    "PactboardInviteDrop = {",
    '  ["ginv-d-1"] = {',
    '    ["id"] = "ginv-d-1",',
    '    ["altName"] = "Test",',
    '    ["requester"] = "gezro82",',
    '    ["note"] = "Discord",',
    '    ["status"] = "open",',
    "    [\"created\"] = 90,",
    "  },",
    "}",
    "PactboardInviteDone = {",
    '  ["ginv-d-old"] = 50,',
    "}",
    "",
  ].join("\n");
  assert.match(body, /PactboardInviteDone/);
  assert.match(body, /ginv-d-1/);
  const done = [...body.matchAll(/\["([^"]+)"\]\s*=\s*(\d+)/g)].filter((m) =>
    body.indexOf("PactboardInviteDone") < body.indexOf(m[0]),
  );
  assert.ok(done.some((m) => m[1] === "ginv-d-old"));
});

console.log(failed ? `\n${failed} failed` : "\nAll passed");
process.exit(failed ? 1 : 0);
