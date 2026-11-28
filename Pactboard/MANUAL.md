# Pactboard manual (Mercenary Pact)

Open the addon with **`/pact`**. Tabs: Home · Atlas · Craft · Trade · Group · Recruit · Ranks · Prefs · Lead (officers).

## Members

### First steps
1. Open `/pact` (Welcome).
2. **Atlas** — full guild roster (online/offline). Link alts (pick → log onto alt → Confirm). Set specialty. Tenure tracks automatically from first sighting.
3. **Craft / Trade** — post what you need or offer; claim jobs.
4. **Discord** — Join Discord from Welcome/Settings.
5. **Verify** — `/pact verify` → paste `!pact Name CODE` in `#get-verified` → `/pact verified` when the bot grants Mercenary Pact.
6. Officers promote verified members to **Sworn Blade** in-game.

### Ranks (natural progression)
| Rank | Typical gate |
| --- | --- |
| Hireling | New |
| Sworn Blade | Discord verified |
| Sellsword | ~30 days in guild + contribution |
| Mercenary | ~60 days + contribution (top auto rank for regular members) |
| Higher | Officer decision |

Contribution comes from crafts, trades (especially Free), and officer bonuses. Check **Ranks**.

### Handy commands
- `/pact` — open UI  
- `/pact verify` — Discord code  
- `/pact verified` — confirm you got the Discord role  
- `/pact who Name` — look someone up  
- `/pact find Specialty` — find crafters  
- `/pact help` — short command list  

## Officers / Lead

Lead is for guild leaders and allowed officers only.

1. Set **Lead access (names)** on Lead (example: `Bald,Nist`). Empty = every game officer. Guild Leader always has Lead.
2. **Import guild ranks** (or Apply ladder) so Sworn Blade / Sellsword / Mercenary map to real ranks.
3. After members `/pact verified`, use **Discord → Sworn Blade → Promote** (or `/pact sworn Name`).
4. Tune life / days gates on Lead; higher ranks stay officer-appointed.
5. Keep the Discord companion running (`companion/pactboard-bridge.mjs`) with Message Content Intent on.

### Officer commands
- `/pact sworn Name` — Discord-linked → Sworn Blade  
- `/pact discordmark Name` — mark Discord linked manually  
- `/pact verify Main Alt` — force-verify an alt  
- `/pact unlink Main Alt` — remove an alt link  
- `/pact bonus Name 5 reason` — contribution bonus  
- `/pact promote Name` — promote to earned Pactboard rank  
- `/pact tenure Name [days]` — view or set days-in-guild  

## Discord companion (one PC)

Leave `node pactboard-bridge.mjs` running. Members only need the addon — not the companion.
