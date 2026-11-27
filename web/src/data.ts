export const DISCORD_INVITE = "https://discord.gg/NftGBw9r";

export const PROFILE = {
  guildName: "Mercenary Pact",
  tagline: "Pactboard — earn your keep.",
  craftPolicy:
    "Mats unless the crafter offers otherwise. Tips welcome, never required.",
  tradePolicy:
    "Members first. Mark Free to guild when you can.",
};

export const RANKS = [
  { id: "recruit", name: "Hireling", minLifetime: 0 },
  { id: "member", name: "Bound", minLifetime: 25 },
  { id: "regular", name: "Blade", minLifetime: 75 },
  { id: "veteran", name: "Veteran", minLifetime: 150 },
  { id: "elite", name: "Elite", minLifetime: 300 },
  { id: "core", name: "Pactsworn", minLifetime: 500 },
] as const;

export type AltLink = { name: string; verified: boolean };

export type Person = {
  main: string;
  alts: AltLink[];
  note: string;
  life: number;
  week: number;
};

export const PEOPLE: Person[] = [
  {
    main: "Thalorin",
    alts: [
      { name: "ThaloLock", verified: true },
      { name: "ThaloAlt", verified: true },
    ],
    note: "Officer · enchanting",
    life: 312,
    week: 18,
  },
  {
    main: "Mirae",
    alts: [{ name: "MiraeHoly", verified: true }],
    note: "Raid heals · free flask crafts on farm nights",
    life: 188,
    week: 12,
  },
  {
    main: "Bram",
    alts: [],
    note: "New recruit — learning Atlas",
    life: 14,
    week: 8,
  },
  {
    main: "Kestrel",
    alts: [
      { name: "KesHerb", verified: true },
      { name: "KesTank", verified: false },
    ],
    note: "Herbs & tanks",
    life: 96,
    week: 21,
  },
  {
    main: "You",
    alts: [{ name: "YouAlt", verified: true }],
    note: "This is your sample card",
    life: 64,
    week: 15,
  },
];

export const PENDING_ALTS = [
  { main: "Bram", alt: "BramMage", code: "4821" },
];

export type CraftRequest = {
  id: string;
  item: string;
  requester: string;
  status: "open" | "claimed" | "done";
  crafter?: string;
  matsReady: boolean;
  pinned?: boolean;
};

export type TradeListing = {
  id: string;
  item: string;
  seller: string;
  price: string;
  status: "open" | "claimed" | "done";
  buyer?: string;
  delivery?: "Meet" | "Mail" | "COD";
  note?: string;
  pinned?: boolean;
};

export const INITIAL_CRAFTS: CraftRequest[] = [
  {
    id: "c1",
    item: "Enchant Weapon - Crusader",
    requester: "Bram",
    status: "open",
    matsReady: true,
    pinned: true,
  },
  {
    id: "c2",
    item: "Flask of Distilled Wisdom x2",
    requester: "Kestrel",
    status: "claimed",
    crafter: "Mirae",
    matsReady: true,
  },
  {
    id: "c3",
    item: "Mooncloth Bag",
    requester: "You",
    status: "done",
    crafter: "Thalorin",
    matsReady: false,
  },
];

export const INITIAL_TRADES: TradeListing[] = [
  {
    id: "t1",
    item: "Lionheart Helm",
    seller: "Thalorin",
    price: "Free to guild",
    status: "open",
    delivery: "Mail",
    note: "SW mailbox OK",
  },
  {
    id: "t2",
    item: "Arcane Crystal x3",
    seller: "Kestrel",
    price: "12g each",
    status: "claimed",
    buyer: "Mirae",
    delivery: "Meet",
  },
  {
    id: "t3",
    item: "Skin of Shadow",
    seller: "You",
    price: "Free to guild",
    status: "done",
    buyer: "Bram",
    delivery: "COD",
  },
];

export const WELCOME_PAGES = [
  {
    title: "Welcome",
    body: "You're in Mercenary Pact. Pactboard is our in-game desk — Atlas, crafts, trades, and the weekly board that feeds rank-ups. Discord is for voice and scheduling.",
  },
  {
    title: "How rank-ups work",
    body: "More activity and contribution = rank up. Fulfilling crafts, completing trades (especially Free to guild), and officer bonuses add lifetime contribution.",
  },
  {
    title: "Crafts & trades",
    body: "Need a craft? Use Craft. Selling or gifting a BoE/mats? Use Trade. Helping the commons is how you climb.",
  },
];

export const WELCOME_CHECKLIST = [
  "Open /pact and skim every tab",
  "Verify alts on Atlas (pick + confirm on the alt)",
  "Check Week for rank progress",
  "Say hi in guild chat",
  "Join Discord",
];

export const COMMON_CRAFTS = [
  "Crusader",
  "Fiery Weapon",
  "Flask of the Titans",
  "Mooncloth",
  "Arcanite Bar",
];

export const TRADE_PRICES = [
  "Free to guild",
  "Negotiate",
  "Tip only",
  "50g",
  "100g",
];

export const EVENTS = [
  { points: 3, person: "Mirae", reason: "craftFulfilled" },
  { points: 2, person: "You", reason: "tradeFreeCompleted" },
  { points: 5, person: "Kestrel", reason: "officerBonus" },
  { points: 1, person: "Thalorin", reason: "tradePricedCompleted" },
];

export type Rank = (typeof RANKS)[number];

export function rankFor(score: number): {
  current: Rank;
  next: Rank | null;
  pct: number;
  need: number;
} {
  let current: Rank = RANKS[0];
  for (const r of RANKS) {
    if (score >= r.minLifetime) current = r;
    else break;
  }
  const next = RANKS.find((r) => r.minLifetime > score) ?? null;
  const floor = current.minLifetime;
  const ceil = next?.minLifetime ?? floor;
  const span = Math.max(1, ceil - floor);
  const pct = next ? Math.min(1, (score - floor) / span) : 1;
  return { current, next, pct, need: next ? next.minLifetime - score : 0 };
}

export const WEEK_ID = "2026-W48";
