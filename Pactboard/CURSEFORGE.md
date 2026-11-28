# CurseForge / WowUp listing

Assets:
- Thumbnail / logo: `docs/curseforge-logo.png`
- Transparent logo: `docs/logo.png`

Interface: **16001** (WoW Forever)

---

## Title

```
Pactboard
```

## Summary (short description — paste into Summary)

```
Guild HQ for WoW Forever: alts, crafts, trades, groups, layers, ranks, and Discord. Type /pact
```

## Categories

- Guild
- Auction & Economy
- Chat & Communication

## Game versions

- WoW Forever / Interface **16001**
- Do **not** mark Retail, Cata Classic, or Era unless you ship a matching TOC

---

## Description (paste into Description — HTML)

CurseForge’s editor accepts HTML. Copy everything inside the fence below:

```html
<p><img src="https://raw.githubusercontent.com/bald-labs/Pactboard/main/docs/logo.png" alt="Pactboard" width="128" height="128" /></p>

<p><b>Pactboard</b> is the in-game guild desk for <b>WoW Forever</b> (<code>Interface: 16001</code>). Black-and-gold board for Mercenary Pact — alts, crafts, trades, groups, layer hops, ranks, and officer tools.</p>

<p>Open with <b><code>/pact</code></b> (also <code>/pactboard</code>).</p>

<h3>Features</h3>
<ul>
  <li><b>Home</b> — board glance, checklist, Needs you attention</li>
  <li><b>Atlas</b> — main/alt links, specialties, tenure, alt invites</li>
  <li><b>Craft</b> — enchant/craft queue with claim, release, and pin</li>
  <li><b>Trade</b> — BoE / mats board (Mail / Meet / COD)</li>
  <li><b>Group</b> — LFM/LFG with Tank / Heal / DPS caps</li>
  <li><b>Layer</b> — guild layer hop (Ask / Host Invite / auto-leave)</li>
  <li><b>Recruit</b> — zone-themed recruitment lines ready to paste</li>
  <li><b>Ranks</b> — weekly contribution ladder</li>
  <li><b>Prefs</b> — minimap, alerts, Discord companion doctor</li>
  <li><b>Lead</b> — officers: ranks, tenure, policies, inbox</li>
</ul>

<h3>Install (WowUp Forever — recommended)</h3>
<ol>
  <li>WowUp → <b>Install from URL</b> → <code>https://github.com/bald-labs/Pactboard</code></li>
  <li>Choose the <b>Forever</b> flavor (<code>Interface: 16001</code>)</li>
  <li>Fully <b>restart</b> the Forever client after the first install</li>
  <li>In game: <code>/pact version</code> should match the latest GitHub release</li>
</ol>

<h3>Manual install</h3>
<ol>
  <li>Download <code>Pactboard-&lt;ver&gt;-forever.zip</code> from
    <a href="https://github.com/bald-labs/Pactboard/releases">GitHub Releases</a></li>
  <li>Extract to <code>World of Warcraft\_forever_\Interface\AddOns\Pactboard</code></li>
  <li>Restart the client (not only <code>/reload</code> on first install)</li>
</ol>

<h3>Discord companion (optional)</h3>
<p>Forever addons cannot call Discord APIs. An optional Node companion posts verify / invite / board mirrors via webhook. See <code>companion/README.md</code> in the repo.</p>

<h3>Not for</h3>
<p>Retail · Cataclysm Classic · Era clients that are not Interface <b>16001</b>.</p>

<h3>Support</h3>
<p>Guild Discord (invite set in Lead / <code>PactboardProfile.lua</code>).<br />
Issues: <a href="https://github.com/bald-labs/Pactboard/issues">GitHub Issues</a></p>
```

---

## After you create the CurseForge project

1. Upload `docs/curseforge-logo.png` as the project logo / avatar.
2. Paste **Summary** and **Description** above.
3. Put the numeric project ID into every TOC:

```
## X-Curse-Project-ID: <id>
```

4. Upload `Pactboard-<ver>.zip` from the [latest release](https://github.com/bald-labs/Pactboard/releases) (or build with `./scripts/package-pactboard.sh`).

## WowUp Forever

Releases ship `Pactboard-<ver>-forever.zip` + `release.json`.

Install from URL: `https://github.com/bald-labs/Pactboard`
