import { ExternalLink, Hammer, ScrollText, Settings, Shield, Store, Users, Trophy } from "lucide-react";
import { useMemo, useState, type SVGProps } from "react";
import {
  COMMON_CRAFTS,
  DISCORD_INVITE,
  EVENTS,
  INITIAL_CRAFTS,
  INITIAL_TRADES,
  PENDING_ALTS,
  PEOPLE,
  PROFILE,
  RANKS,
  TRADE_PRICES,
  WEEK_ID,
  WELCOME_CHECKLIST,
  WELCOME_PAGES,
  rankFor,
  type CraftRequest,
  type TradeListing,
} from "./data";

type Tab = "welcome" | "atlas" | "craft" | "trade" | "week" | "settings" | "lead";

const TABS: { id: Tab; label: string; icon: typeof Users }[] = [
  { id: "welcome", label: "Welcome", icon: ScrollText },
  { id: "atlas", label: "Atlas", icon: Users },
  { id: "craft", label: "Craft", icon: Hammer },
  { id: "trade", label: "Trade", icon: Store },
  { id: "week", label: "Week", icon: Trophy },
  { id: "settings", label: "Settings", icon: Settings },
  { id: "lead", label: "Lead", icon: Shield },
];

function SpadeIcon(props: SVGProps<SVGSVGElement>) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" {...props}>
      <path d="M12 2C8.2 7 3.5 10.6 3.5 14.8c0 3.5 2.7 6 5.8 6 1.2 0 2.3-.4 2.7-1.1v.1c-.5 1.9-1.8 3.3-3.3 4h7.6c-1.5-.7-2.8-2.1-3.3-4v-.1c.4.7 1.5 1.1 2.7 1.1 3.1 0 5.8-2.5 5.8-6C20.5 10.6 15.8 7 12 2z" />
    </svg>
  );
}

function statusClass(status: string) {
  if (status === "open") return "text-moss";
  if (status === "claimed") return "text-gold-soft";
  return "text-ink-mute";
}

function DiscordButton({ className = "" }: { className?: string }) {
  return (
    <a
      href={DISCORD_INVITE}
      target="_blank"
      rel="noreferrer"
      className={`inline-flex items-center justify-center gap-2 rounded-md border border-gold/50 bg-panel-2 px-3 py-2 text-sm font-semibold text-gold-soft transition hover:bg-gold hover:text-[#1a1608] ${className}`}
    >
      Discord
      <ExternalLink className="size-3.5 opacity-80" />
    </a>
  );
}

function ProgressBar({ pct }: { pct: number }) {
  return (
    <div className="h-2 w-full overflow-hidden rounded-full bg-panel-3">
      <div
        className="h-full rounded-full bg-gold transition-[width] duration-500"
        style={{ width: `${Math.round(pct * 100)}%` }}
      />
    </div>
  );
}

export default function App() {
  const [tab, setTab] = useState<Tab>("welcome");
  const [crafts, setCrafts] = useState<CraftRequest[]>(INITIAL_CRAFTS);
  const [trades, setTrades] = useState<TradeListing[]>(INITIAL_TRADES);
  const [craftItem, setCraftItem] = useState("");
  const [tradeItem, setTradeItem] = useState("");
  const [tradePrice, setTradePrice] = useState("Free to guild");
  const [tradeDelivery, setTradeDelivery] = useState<"Meet" | "Mail" | "COD">("Meet");
  const [craftFilter, setCraftFilter] = useState<"open" | "active" | "mine" | "all">("open");
  const [tradeFilter, setTradeFilter] = useState<"open" | "active" | "mine" | "all">("open");
  const [toast, setToast] = useState<string | null>(null);

  const you = PEOPLE.find((p) => p.main === "You")!;
  const youRank = rankFor(you.life);

  const standings = useMemo(
    () => [...PEOPLE].sort((a, b) => b.week - a.week || b.life - a.life),
    [],
  );

  const promotionReady = useMemo(
    () =>
      PEOPLE.filter((p) => {
        const r = rankFor(p.life);
        return r.current.minLifetime >= 25 && p.main !== "Thalorin";
      }).slice(0, 3),
    [],
  );

  const filteredCrafts = useMemo(() => {
    return crafts
      .filter((c) => {
        if (craftFilter === "open") return c.status === "open";
        if (craftFilter === "active") return c.status === "open" || c.status === "claimed";
        if (craftFilter === "mine") return c.requester === "You" || c.crafter === "You";
        return true;
      })
      .slice()
      .sort((a, b) => Number(!!b.pinned) - Number(!!a.pinned));
  }, [crafts, craftFilter]);

  const filteredTrades = useMemo(() => {
    return trades
      .filter((t) => {
        if (tradeFilter === "open") return t.status === "open";
        if (tradeFilter === "active") return t.status === "open" || t.status === "claimed";
        if (tradeFilter === "mine") return t.seller === "You" || t.buyer === "You";
        return true;
      })
      .slice()
      .sort((a, b) => Number(!!b.pinned) - Number(!!a.pinned));
  }, [trades, tradeFilter]);

  const openCrafts = crafts.filter((c) => c.status === "open").length;
  const openTrades = trades.filter((t) => t.status === "open").length;

  function flash(msg: string) {
    setToast(msg);
    window.setTimeout(() => setToast(null), 2200);
  }

  function claimCraft(id: string) {
    setCrafts((prev) =>
      prev.map((c) =>
        c.id === id && c.status === "open"
          ? { ...c, status: "claimed", crafter: "You" }
          : c,
      ),
    );
    flash("Claimed — requester gets a whisper in-game.");
  }

  function togglePinCraft(id: string) {
    setCrafts((prev) =>
      prev.map((c) => (c.id === id ? { ...c, pinned: !c.pinned } : c)),
    );
    flash("Pin toggled (syncs to guild in-game).");
  }

  function togglePinTrade(id: string) {
    setTrades((prev) =>
      prev.map((t) => (t.id === id ? { ...t, pinned: !t.pinned } : t)),
    );
    flash("Pin toggled (syncs to guild in-game).");
  }

  function completeCraft(id: string) {
    setCrafts((prev) =>
      prev.map((c) => (c.id === id ? { ...c, status: "done", crafter: c.crafter ?? "You" } : c)),
    );
    flash("+3 contribution for craft fulfilled (sample).");
  }

  function postCraft() {
    if (!craftItem.trim()) {
      flash("Pick a craft first.");
      return;
    }
    setCrafts((prev) => [
      {
        id: `c-${Date.now()}`,
        item: craftItem.trim(),
        requester: "You",
        status: "open",
        matsReady: true,
      },
      ...prev,
    ]);
    setCraftItem("");
    flash("Craft requested on the commons.");
  }

  function claimTrade(id: string) {
    setTrades((prev) =>
      prev.map((t) =>
        t.id === id && t.status === "open" ? { ...t, status: "claimed", buyer: "You" } : t,
      ),
    );
    flash("Trade claimed.");
  }

  function completeTrade(id: string) {
    setTrades((prev) =>
      prev.map((t) => (t.id === id ? { ...t, status: "done" } : t)),
    );
    flash("Trade completed — contribution awarded to seller (sample).");
  }

  function postTrade() {
    if (!tradeItem.trim()) {
      flash("Pick an item first.");
      return;
    }
    setTrades((prev) => [
      {
        id: `t-${Date.now()}`,
        item: tradeItem.trim(),
        seller: "You",
        price: tradePrice.trim() || "Free to guild",
        delivery: tradeDelivery,
        status: "open",
      },
      ...prev,
    ]);
    setTradeItem("");
    setTradePrice("Free to guild");
    setTradeDelivery("Meet");
    flash("Listing posted.");
  }

  return (
    <div className="mx-auto flex min-h-screen max-w-5xl flex-col px-4 py-6 sm:px-6 sm:py-10">
      <header className="mb-6 flex flex-col gap-5 sm:mb-8 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-start gap-4">
          <div className="tabard-frame relative shrink-0 overflow-hidden rounded-lg bg-panel ring-1 ring-gold/35">
            <img
              src="/spade.png"
              alt="Pactboard gold spade crest"
              className="h-24 w-24 object-cover sm:h-28 sm:w-28"
            />
          </div>
          <div>
            <p className="flex items-center gap-2 text-xs font-semibold uppercase tracking-[0.22em] text-gold">
              <img src="/spade.png" alt="" className="size-4 rounded-sm object-cover" />
              Pactboard
            </p>
            <h1 className="font-display text-4xl font-semibold tracking-tight text-ink sm:text-5xl">
              {PROFILE.guildName}
            </h1>
            <p className="mt-1 max-w-xl text-ink-dim">{PROFILE.tagline}</p>
            <p className="mt-2 text-xs text-ink-mute">
              Web preview · Pactboard 3.4 · Settings tab, layout fixes
            </p>
          </div>
        </div>
        <DiscordButton className="self-start sm:self-auto" />
      </header>

      <div className="filigree-edge mb-3 h-px w-full opacity-80" />

      <nav className="mb-4 flex flex-wrap gap-2">
        {TABS.map(({ id, label, icon: Icon }) => {
          const active = tab === id;
          return (
            <button
              key={id}
              type="button"
              onClick={() => setTab(id)}
              className={`inline-flex items-center gap-2 rounded-md border px-3 py-2 text-sm font-medium transition ${
                active
                  ? "border-gold/55 bg-panel-2 text-gold-soft shadow-[inset_0_0_0_1px_rgba(212,175,55,0.15)]"
                  : "border-line/80 bg-panel text-ink-dim hover:border-gold/35 hover:text-ink"
              }`}
            >
              <Icon className="size-4" />
              {label}
            </button>
          );
        })}
      </nav>

      <main className="tabard-frame flex-1 rounded-xl bg-panel/95 p-4 sm:p-6">
        {tab === "atlas" && (
          <section className="space-y-4">
            <h2 className="font-display text-2xl text-gold-soft">Atlas</h2>
            <p className="text-sm text-ink-dim">
              Verify alts: request on your main, log onto the alt, Confirm. Officers can
              force-verify on Lead.
            </p>
            {PENDING_ALTS.length > 0 && (
              <div className="rounded-lg border border-gold/35 bg-panel-2 p-3">
                <p className="text-xs font-semibold uppercase tracking-wide text-gold-soft">
                  Pending verify
                </p>
                {PENDING_ALTS.map((p) => (
                  <div
                    key={`${p.main}-${p.alt}`}
                    className="mt-2 flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between"
                  >
                    <p className="text-sm text-ink">
                      {p.main} → {p.alt}{" "}
                      <span className="text-ink-mute">code {p.code}</span>
                    </p>
                    <button
                      type="button"
                      onClick={() => flash(`Confirmed ${p.alt} under ${p.main} (sample).`)}
                      className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                    >
                      Confirm
                    </button>
                  </div>
                ))}
              </div>
            )}
            <ul className="divide-y divide-line">
              {PEOPLE.map((p) => {
                const r = rankFor(p.life);
                const allOk = p.alts.length === 0 || p.alts.every((a) => a.verified);
                return (
                  <li
                    key={p.main}
                    className="flex flex-col gap-1 py-3 sm:flex-row sm:items-center sm:justify-between"
                  >
                    <div>
                      <p className="font-semibold text-ink">
                        {p.main}{" "}
                        <span className="font-normal text-gold">{r.current.name}</span>
                        <span
                          className={`ml-2 text-[10px] font-semibold uppercase ${
                            allOk ? "text-moss" : "text-gold-soft"
                          }`}
                        >
                          {p.alts.length === 0 ? "main" : allOk ? "verified" : "check alts"}
                        </span>
                      </p>
                      <p className="text-sm text-ink-mute">{p.note}</p>
                      {p.alts.length > 0 && (
                        <p className="text-xs text-ink-dim">
                          alts:{" "}
                          {p.alts
                            .map((a) => `${a.name}${a.verified ? " (ok)" : " (unverified)"}`)
                            .join(" · ")}
                        </p>
                      )}
                    </div>
                    <p className="text-sm text-ink-dim">{p.life} lifetime</p>
                  </li>
                );
              })}
            </ul>
          </section>
        )}

        {tab === "craft" && (
          <section className="space-y-4">
            <h2 className="font-display text-2xl text-gold-soft">Craft</h2>
            <p className="text-sm text-ink-dim">{PROFILE.craftPolicy}</p>
            <div className="flex flex-col gap-2 sm:flex-row">
              <select
                value={craftItem}
                onChange={(e) => setCraftItem(e.target.value)}
                className="flex-1 rounded-md border border-line bg-panel-2 px-3 py-2 text-sm text-ink outline-none ring-gold/40 focus:ring-2"
              >
                <option value="">Pick craft…</option>
                {COMMON_CRAFTS.map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>
              <button
                type="button"
                onClick={postCraft}
                className="rounded-md bg-gold px-4 py-2 text-sm font-semibold text-[#1a1808] hover:bg-gold-soft"
              >
                Request
              </button>
            </div>
            <div className="flex flex-wrap gap-2">
              {(["open", "active", "mine", "all"] as const).map((f) => (
                <button
                  key={f}
                  type="button"
                  onClick={() => setCraftFilter(f)}
                  className={`rounded-md border px-3 py-1 text-xs font-semibold uppercase ${
                    craftFilter === f
                      ? "border-gold/50 bg-panel-2 text-gold-soft"
                      : "border-line text-ink-mute"
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>
            <ul className="space-y-2">
              {filteredCrafts.map((c) => (
                <li
                  key={c.id}
                  className="flex flex-col gap-2 rounded-lg border border-line bg-panel-2 px-3 py-3 sm:flex-row sm:items-center sm:justify-between"
                >
                  <div>
                    <p className={`text-xs font-semibold uppercase ${statusClass(c.status)}`}>
                      {c.pinned ? "pinned · " : ""}
                      {c.status}
                    </p>
                    <p className="font-medium">
                      {c.pinned ? <span className="text-gold">★ </span> : null}
                      {c.item}
                    </p>
                    <p className="text-xs text-ink-mute">
                      {c.requester}
                      {c.crafter ? ` → ${c.crafter}` : ""}
                      {c.matsReady ? " · mats ready" : ""}
                    </p>
                  </div>
                  <div className="flex gap-2">
                    <button
                      type="button"
                      onClick={() => togglePinCraft(c.id)}
                      className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                    >
                      {c.pinned ? "Unpin" : "Pin"}
                    </button>
                    {c.status === "open" && (
                      <button
                        type="button"
                        onClick={() => claimCraft(c.id)}
                        className="rounded-md border border-line px-3 py-1.5 text-sm hover:border-gold/40"
                      >
                        Claim
                      </button>
                    )}
                    {c.status === "claimed" && (
                      <button
                        type="button"
                        onClick={() => completeCraft(c.id)}
                        className="rounded-md border border-line px-3 py-1.5 text-sm hover:border-gold/40"
                      >
                        Done
                      </button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          </section>
        )}

        {tab === "trade" && (
          <section className="space-y-4">
            <h2 className="font-display text-2xl text-gold-soft">Trade</h2>
            <p className="text-sm text-ink-dim">{PROFILE.tradePolicy}</p>
            <div className="flex flex-col gap-2 sm:flex-row">
              <select
                value={tradeItem}
                onChange={(e) => setTradeItem(e.target.value)}
                className="flex-1 rounded-md border border-line bg-panel-2 px-3 py-2 text-sm outline-none ring-gold/40 focus:ring-2"
              >
                <option value="">Pick item…</option>
                <option value="BoE weapon">BoE weapon</option>
                <option value="BoE armor">BoE armor</option>
                <option value="Herb stack">Herb stack</option>
                <option value="Ore / bars">Ore / bars</option>
                <option value="Flask / pot stack">Flask / pot stack</option>
              </select>
              <select
                value={tradePrice}
                onChange={(e) => setTradePrice(e.target.value)}
                className="w-full rounded-md border border-line bg-panel-2 px-3 py-2 text-sm outline-none ring-gold/40 sm:w-44 focus:ring-2"
              >
                {TRADE_PRICES.map((price) => (
                  <option key={price} value={price}>
                    {price}
                  </option>
                ))}
              </select>
              <select
                value={tradeDelivery}
                onChange={(e) =>
                  setTradeDelivery(e.target.value as "Meet" | "Mail" | "COD")
                }
                className="w-full rounded-md border border-line bg-panel-2 px-3 py-2 text-sm outline-none ring-gold/40 sm:w-28 focus:ring-2"
              >
                <option value="Meet">Meet</option>
                <option value="Mail">Mail</option>
                <option value="COD">COD</option>
              </select>
              <button
                type="button"
                onClick={postTrade}
                className="rounded-md bg-gold px-4 py-2 text-sm font-semibold text-[#1a1808] hover:bg-gold-soft"
              >
                List
              </button>
            </div>
            <div className="flex flex-wrap gap-2">
              {(["open", "active", "mine", "all"] as const).map((f) => (
                <button
                  key={f}
                  type="button"
                  onClick={() => setTradeFilter(f)}
                  className={`rounded-md border px-3 py-1 text-xs font-semibold uppercase ${
                    tradeFilter === f
                      ? "border-gold/50 bg-panel-2 text-gold-soft"
                      : "border-line text-ink-mute"
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>
            <ul className="space-y-2">
              {filteredTrades.map((t) => (
                <li
                  key={t.id}
                  className="flex flex-col gap-2 rounded-lg border border-line bg-panel-2 px-3 py-3 sm:flex-row sm:items-center sm:justify-between"
                >
                  <div>
                    <p className={`text-xs font-semibold uppercase ${statusClass(t.status)}`}>
                      {t.pinned ? "pinned · " : ""}
                      {t.status}
                    </p>
                    <p className="font-medium">
                      {t.pinned ? <span className="text-gold">★ </span> : null}
                      {t.item}{" "}
                      <span className="text-sm font-normal text-ink-dim">
                        ({t.price} · {t.delivery || "Meet"})
                      </span>
                    </p>
                    <p className="text-xs text-ink-mute">
                      {t.seller}
                      {t.buyer ? ` → ${t.buyer}` : ""}
                      {t.note ? ` · ${t.note}` : ""}
                    </p>
                  </div>
                  <div className="flex gap-2">
                    <button
                      type="button"
                      onClick={() => togglePinTrade(t.id)}
                      className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                    >
                      {t.pinned ? "Unpin" : "Pin"}
                    </button>
                    {t.status === "open" && t.seller !== "You" && (
                      <button
                        type="button"
                        onClick={() => claimTrade(t.id)}
                        className="rounded-md border border-line px-3 py-1.5 text-sm hover:border-gold/40"
                      >
                        Claim
                      </button>
                    )}
                    {t.status === "claimed" && (
                      <button
                        type="button"
                        onClick={() => completeTrade(t.id)}
                        className="rounded-md border border-line px-3 py-1.5 text-sm hover:border-gold/40"
                      >
                        Done
                      </button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          </section>
        )}

        {tab === "welcome" && (
          <section className="space-y-5">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div className="flex items-center gap-2">
                <SpadeIcon className="size-5 text-gold" />
                <h2 className="font-display text-2xl text-gold-soft">Welcome</h2>
              </div>
              <DiscordButton />
            </div>
            <div className="rounded-lg border border-gold/30 bg-panel-2 px-3 py-3 text-sm text-ink-dim">
              <span className="font-semibold text-gold-soft">At a glance</span>
              {" — "}
              {openCrafts} open crafts · {openTrades} open trades ·{" "}
              {crafts.filter((c) => c.pinned).length + trades.filter((t) => t.pinned).length}{" "}
              pinned · {PENDING_ALTS.length} alt confirms waiting
            </div>
            <div className="rounded-lg border border-line bg-panel-2 px-3 py-3 text-sm text-ink-dim">
              <span className="font-semibold text-gold-soft">Your desk</span>
              {" — "}
              {
                crafts.filter((c) => c.requester === "You" && c.status === "open").length
              }{" "}
              of your crafts open ·{" "}
              {
                trades.filter((t) => t.seller === "You" && t.status === "open").length
              }{" "}
              of your trades ·{" "}
              {
                crafts.filter(
                  (c) =>
                    c.status === "claimed" &&
                    (c.requester === "You" || c.crafter === "You"),
                ).length
              }{" "}
              claims involving you
              <div className="mt-2">
                <button
                  type="button"
                  onClick={() => {
                    setCraftFilter("mine");
                    setTab("craft");
                  }}
                  className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                >
                  My posts
                </button>
              </div>
            </div>
            <div className="flex flex-wrap gap-2">
              {(
                [
                  ["craft", `Craft (${openCrafts})`],
                  ["trade", `Trade (${openTrades})`],
                  ["atlas", "Atlas"],
                  ["week", "Week"],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  onClick={() => setTab(id)}
                  className="rounded-md border border-gold/40 bg-panel-2 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                >
                  {label}
                </button>
              ))}
            </div>
            <button
              type="button"
              onClick={() => setTab("settings")}
              className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
            >
              Open Settings (Discord bridge & toggles)
            </button>
            {WELCOME_PAGES.map((page) => (
              <div key={page.title}>
                <h3 className="font-semibold text-gold">{page.title}</h3>
                <p className="mt-1 text-sm leading-relaxed text-ink-dim">{page.body}</p>
              </div>
            ))}
            <div>
              <h3 className="font-semibold text-gold">Checklist</h3>
              <ul className="mt-2 space-y-1 text-sm text-ink-dim">
                {WELCOME_CHECKLIST.map((item) => (
                  <li key={item}>• {item}</li>
                ))}
              </ul>
            </div>
          </section>
        )}

        {tab === "settings" && (
          <section className="space-y-5">
            <h2 className="font-display text-2xl text-gold-soft">Settings</h2>
            <p className="text-sm text-ink-dim">
              Discord bridge, webhook, and board preferences — moved off Welcome.
            </p>
            <div className="rounded-lg border border-gold/30 bg-panel-2 p-4">
              <h3 className="font-semibold text-gold-soft">Discord bridge</h3>
              <p className="mt-2 text-sm leading-relaxed text-ink-dim">
                Paste a webhook URL from Discord → Integrations → Webhooks. It looks like{" "}
                <code className="text-ink">https://discord.com/api/webhooks/ID/TOKEN</code>
                — not a channel link.
              </p>
              <ol className="mt-3 list-decimal space-y-1 pl-5 text-sm text-ink-dim">
                <li>Create a Discord webhook for your guild channel</li>
                <li>
                  Save it in-game on Settings, or in{" "}
                  <code className="text-ink">companion/config.json</code>
                </li>
                <li>
                  Run <code className="text-ink">node companion/pactboard-bridge.mjs</code>
                </li>
                <li>
                  <code className="text-ink">/pact bridge test</code> then{" "}
                  <code className="text-ink">/reload</code>
                </li>
              </ol>
              <button
                type="button"
                onClick={() =>
                  flash("Sample: queued craft + guild line for the companion (in-game).")
                }
                className="mt-3 rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
              >
                Simulate bridge test
              </button>
            </div>
            <div className="flex flex-wrap gap-2">
              {(
                [
                  "Mirror guild chat: ON",
                  "Mirror crafts: ON",
                  "Mirror trades: ON",
                  "Guild announce: ON",
                  "Minimap button: ON",
                  "Compact cards: OFF",
                ] as const
              ).map((label) => (
                <button
                  key={label}
                  type="button"
                  onClick={() => flash(`${label} (sample toggle).`)}
                  className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
                >
                  {label}
                </button>
              ))}
            </div>
          </section>
        )}

        {tab === "week" && (
          <section className="space-y-6">
            <div>
              <h2 className="font-display text-2xl text-gold-soft">This Week</h2>
              <p className="text-sm text-ink-mute">{WEEK_ID}</p>
              <p className="mt-2 text-sm text-ink-dim">
                Leader rule: more activity & contribution = rank up. Crafts, trades, and
                bonuses feed lifetime rank.
              </p>
            </div>

            <div className="rounded-lg border border-gold/30 bg-panel-2 p-4">
              <p className="text-sm text-ink-dim">You</p>
              <p className="font-display text-2xl text-gold-soft">
                {youRank.current.name}{" "}
                <span className="text-base text-ink-dim">
                  · week {you.week} · lifetime {you.life}
                </span>
              </p>
              {youRank.next ? (
                <div className="mt-3 space-y-1">
                  <div className="flex justify-between text-xs text-ink-mute">
                    <span>Next: {youRank.next.name}</span>
                    <span>{youRank.need} pts to go</span>
                  </div>
                  <ProgressBar pct={youRank.pct} />
                </div>
              ) : (
                <p className="mt-2 text-sm text-moss">Top contribution rank.</p>
              )}
            </div>

            <div>
              <h3 className="mb-2 font-semibold text-gold">Rank ladder</h3>
              <ul className="grid gap-1 sm:grid-cols-2">
                {RANKS.map((r) => (
                  <li
                    key={r.id}
                    className={`rounded-md border px-3 py-2 text-sm ${
                      r.id === youRank.current.id
                        ? "border-gold/40 bg-panel-2 text-gold-soft"
                        : "border-line text-ink-dim"
                    }`}
                  >
                    {r.name} — {r.minLifetime} lifetime
                    {r.id === youRank.current.id ? " · you" : ""}
                  </li>
                ))}
              </ul>
            </div>

            <div>
              <h3 className="mb-2 font-semibold text-gold">Promotion ready (officers)</h3>
              <ul className="space-y-2">
                {promotionReady.map((p) => {
                  const r = rankFor(p.life);
                  return (
                    <li
                      key={p.main}
                      className="flex items-center justify-between rounded-md border border-line bg-panel-2 px-3 py-2 text-sm"
                    >
                      <span>
                        {p.main} earned <span className="text-gold">{r.current.name}</span> (
                        {p.life} life)
                      </span>
                      <button
                        type="button"
                        onClick={() => flash(`Marked ${p.main} promoted to ${r.current.name} (sample).`)}
                        className="rounded-md bg-panel-3 px-3 py-1 text-xs font-semibold text-gold-soft hover:bg-line"
                      >
                        Promote
                      </button>
                    </li>
                  );
                })}
              </ul>
            </div>

            <div>
              <h3 className="mb-2 font-semibold text-gold">Weekly standings</h3>
              <ol className="space-y-1 text-sm">
                {standings.map((p, i) => {
                  const r = rankFor(p.life);
                  return (
                    <li
                      key={p.main}
                      className="grid grid-cols-[2rem_1fr_auto] gap-2 border-b border-line/60 py-2 text-ink-dim"
                    >
                      <span className="text-ink-mute">{i + 1}.</span>
                      <span>
                        <span className="text-ink">{p.main}</span>{" "}
                        <span className="text-gold">{r.current.name}</span>
                      </span>
                      <span>
                        week {p.week} · life {p.life}
                      </span>
                    </li>
                  );
                })}
              </ol>
            </div>

            <div>
              <h3 className="mb-2 font-semibold text-gold">Recent contribution</h3>
              <ul className="space-y-1 text-sm text-ink-dim">
                {EVENTS.map((e, i) => (
                  <li key={`${e.person}-${i}`}>
                    +{e.points} {e.person} — {e.reason}
                  </li>
                ))}
              </ul>
            </div>
          </section>
        )}

        {tab === "lead" && (
          <section className="space-y-5">
            <div>
              <h2 className="font-display text-2xl text-gold-soft">Lead · Officer</h2>
              <p className="mt-1 text-sm text-ink-dim">
                Sample of the in-game Lead tab — edit policies, weights, ranks, and force-verify
                alts. Visible only to officers and the guild leader.
              </p>
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              {(
                [
                  ["Guild name", PROFILE.guildName],
                  ["Tagline", PROFILE.tagline],
                  ["Discord", DISCORD_INVITE],
                  ["Craft policy", PROFILE.craftPolicy],
                ] as const
              ).map(([label, value]) => (
                <label key={label} className="block space-y-1 text-sm">
                  <span className="text-gold">{label}</span>
                  <input
                    readOnly
                    value={value}
                    className="w-full rounded-md border border-line bg-panel-2 px-3 py-2 text-ink-dim outline-none"
                  />
                </label>
              ))}
            </div>
            <div>
              <h3 className="mb-2 font-semibold text-gold">Ranks (Pactboard ↔ guild)</h3>
              <p className="mb-2 text-xs text-ink-mute">
                Officers add, rename, delete, and map each threshold to a guild roster rank.
                Import guild ranks rebuilds the ladder from the roster.
              </p>
              <ul className="space-y-2">
                {RANKS.map((r) => (
                  <li
                    key={r.id}
                    className="flex flex-col gap-2 rounded-lg border border-line bg-panel-2 px-3 py-2 sm:flex-row sm:items-center sm:justify-between"
                  >
                    <p className="text-sm text-ink">
                      {r.name}{" "}
                      <span className="text-ink-mute">· {r.minLifetime} life</span>
                    </p>
                    <div className="flex gap-2">
                      <button
                        type="button"
                        onClick={() => flash(`Saved ${r.name} (sample).`)}
                        className="rounded-md border border-gold/40 px-2 py-1 text-xs text-gold-soft"
                      >
                        Save
                      </button>
                      <button
                        type="button"
                        onClick={() => flash(`Mapped ${r.name} to guild rank (sample).`)}
                        className="rounded-md border border-line px-2 py-1 text-xs text-ink-dim"
                      >
                        Guild…
                      </button>
                      <button
                        type="button"
                        onClick={() => flash(`Deleted ${r.name} (sample).`)}
                        className="rounded-md border border-line px-2 py-1 text-xs text-ink-dim"
                      >
                        Del
                      </button>
                    </div>
                  </li>
                ))}
              </ul>
              <button
                type="button"
                onClick={() => flash("Imported guild ranks into Pactboard (sample).")}
                className="mt-2 rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft hover:bg-gold/10"
              >
                Import guild ranks
              </button>
            </div>
            <div>
              <h3 className="mb-2 font-semibold text-gold">Pending alt verifications</h3>
              <ul className="space-y-2">
                {PENDING_ALTS.map((p) => (
                  <li
                    key={`${p.main}-${p.alt}`}
                    className="flex flex-col gap-2 rounded-lg border border-line bg-panel-2 px-3 py-3 sm:flex-row sm:items-center sm:justify-between"
                  >
                    <p className="text-sm">
                      {p.main} → {p.alt}{" "}
                      <span className="text-ink-mute">code {p.code}</span>
                    </p>
                    <div className="flex gap-2">
                      <button
                        type="button"
                        onClick={() => flash(`Force-verified ${p.alt} under ${p.main}.`)}
                        className="rounded-md border border-gold/40 px-3 py-1.5 text-sm text-gold-soft"
                      >
                        Force OK
                      </button>
                      <button
                        type="button"
                        onClick={() => flash(`Rejected pending link for ${p.alt}.`)}
                        className="rounded-md border border-line px-3 py-1.5 text-sm text-ink-dim"
                      >
                        Reject
                      </button>
                    </div>
                  </li>
                ))}
              </ul>
            </div>
            <button
              type="button"
              onClick={() => flash("Weekly board reset (sample).")}
              className="rounded-md border border-line px-4 py-2 text-sm text-ink-dim hover:border-gold/40"
            >
              Reset week board
            </button>
          </section>
        )}
      </main>

      <div className="filigree-edge mt-3 h-px w-full opacity-70" />

      <footer className="mt-6 flex flex-col gap-2 text-xs text-ink-mute sm:flex-row sm:items-center sm:justify-between">
        <p className="flex items-center gap-2">
          <SpadeIcon className="size-3 text-gold" />
          In-game install: drop the addon folder into{" "}
          <code className="text-ink-dim">Interface/AddOns/Pactboard</code> ·{" "}
          <code className="text-ink-dim">/pact</code>
        </p>
        <a
          href={DISCORD_INVITE}
          target="_blank"
          rel="noreferrer"
          className="text-gold hover:text-gold-soft hover:underline"
        >
          discord.gg/NftGBw9r
        </a>
      </footer>

      {toast && (
        <div className="fixed top-20 left-1/2 z-50 -translate-x-1/2 rounded-md border border-gold/50 bg-[#0c0b08]/95 px-5 py-3 text-sm font-medium text-gold-soft shadow-lg backdrop-blur">
          {toast}
        </div>
      )}
    </div>
  );
}
