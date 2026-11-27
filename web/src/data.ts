export const DISCORD_INVITE = "https://discord.gg/NftGBw9r";

export const PROFILE = {
  guildName: "Mercenary Pact",
  tagline: "The Pact — earn your keep.",
  craftPolicy:
    "Provide mats unless the crafter offers otherwise. Tips appreciated, never required.",
  tradePolicy:
    "Members first. Price fairly. Mark Free to guild when you can spare it.",
};

export const RANKS = [
  { id: "recruit", name: "Recruit", minLifetime: 0 },
  { id: "member", name: "Member", minLifetime: 25 },
  { id: "regular", name: "Regular", minLifetime: 75 },
  { id: "veteran", name: "Veteran", minLifetime: 150 },
  { id: "elite", name: "Elite", minLifetime: 300 },
  { id: "core", name: "Core", minLifetime: 500 },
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
};

export type TradeListing = {
  id: string;
  item: string;
  seller: string;
  price: string;
  status: "open" | "claimed" | "done";
  buyer?: string;
};

export const INITIAL_CRAFTS: CraftRequest[] = [
  {
    id: "c1",
    item: "Enchant Weapon - Crusader",
    requester: "Bram",
    status: "open",
    matsReady: true,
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
  },
  {
    id: "t2",
    item: "Arcane Crystal x3",
    seller: "Kestrel",
    price: "12g each",
    status: "claimed",
    buyer: "Mirae",
  },
  {
    id: "t3",
    item: "Skin of Shadow",
    seller: "You",
    price: "Free to guild",
    status: "done",
    buyer: "Bram",
  },
];

export const WELCOME_PAGES = [
  {
    title: "Welcome",
    body: "You're in Mercenary Pact. The Pact is our in-game desk — Atlas, crafts, trades, and the weekly board that feeds rank-ups. Discord is for voice and scheduling.",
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
  "Skim every tab in The Pact",
  "Claim your main and alts on Atlas",
  "Read how rank-ups work on This Week",
  "Say hi in guild chat",
  "Join Discord with the button above",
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
