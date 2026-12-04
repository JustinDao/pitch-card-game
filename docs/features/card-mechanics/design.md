# Card mechanics

**Status:** implemented · **Updated:** 2026-12-03 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Defines card data fields, the card power budget, digital-first keywords (**Overclock**, **Sync**, **Spell-Weave**, **Revenge**, **Chambered**, **Chamber Counter**, **On-Hit**), the universal **Common** card pool, and the four initial Hero kits. Serves **Every Card Is Three Decisions** and **Escalating Endgame, Not Wet-Noodle Fatigue**.

## Rules

1. **Card fields & deck legality:** Every playable deck card defines:
   - `id`, `name`, `style` (`Hex`, `Brawl`, `Shadow`, `Chem`, or `Common`)
   - `type` (`Attack` or `Technique`)
   - `cost` (`0`–`4` Charge), `power` (`Attack` only), `guard` (`1`–`4`), `charge` (`1` or `2` generated when channeled)
   - **Deck legality:** A Hero may include any card matching their `primary_style`, `secondary_style`, or **`Common`** (up to `2` copies per card, `24` cards total). Ephemeral tokens (*Surge Cell*) cannot be put in decks.
2. **Keywords:**
   - **On-Hit:** Fires during Combat Step ([duel-loop](../duel-loop/design.md)) iff `Unblocked Damage > 0`.
   - **Overclock (+X / bonus):** Whenever this card is **channeled** during Main Phase, permanently apply its Overclock upgrade to this specific card instance for the rest of the match (stacks up to `Max Overclock Stacks`).
   - **Sync `[Style]`:** Triggers when played if **at least 1 Charge** spent to pay this card's cost came from channeling a card matching `[Style]` this turn (or, for `0`-cost cards, if a `[Style]` card was channeled this turn). **Common** cards and *Surge Cell* generate untyped Charge and do not satisfy `[Style]` Sync.
   - **Spell-Weave:** Bonus active iff you have played at least `1` **Technique** earlier this turn.
   - **Revenge:** Bonus active iff your Hero lost `>= 1` HP during the rival's previous turn.
   - **Chambered:** Bonus active iff the card was played directly from the **Chamber**.
   - **Chamber Counter:** Bonus active iff the card was flipped to Guard from the **Chamber** during the Guard Window.
   - **Shield X (Buff):** Absorbs the next `X` unblocked damage dealt to your Hero before expiring at the start of your next turn.
3. **Power budget:**
   - Base value of spending **1 card from hand = 3 points** (`Guard 3`, or Channel for `1–2` Charge).
   - **1-Charge cards** carry full offensive/defensive rate (`Guard 3`); **2-Charge cards** pay ~1 point (`Guard 2` or scaling **Overclock**).
   - Expected Attack rate by Cost (1-Charge baseline):
     - `0 Cost`: **3–4 Power** (or **3 Power + On-Hit / conditional +2**).
     - `1 Cost`: **5 Power** vanilla, or **4 Power + strong On-Hit / Overclock**.
     - `2 Cost`: **6–7 Power** (or **5 Power + Overclock + conditional +2**).
     - `3 Cost`: **8–9 Power** (Chamber/Sync finisher).

## Initial 4 Heroes & Common Pool

Each starter deck runs `2` copies of `12` distinct cards (`11` class cards + `1` **Common** card = `24` cards).

### Hero 1: Sera, Foundry Enforcer (`Hex` / `Brawl`)
- **Signature — Piston Jab (Cost 2, 1/Turn, Attack):** **3 Power** (`4 Power` if you played another Attack this turn).
- **Starter Deck (×2 each):** *Knuckle Check* (`0C 3P/3G/1Ch`, Sync `[Hex]` +1P; On-Hit Shield 1), *Haymaker* (`2C 6P/3G/1Ch`, Chambered +2P), *Guard Breaker* (`2C 7P/3G/1Ch`, Sync `[Hex]` Ignores Shield; On-Hit Flush Chamber), *Arc Capacitor* (`0C Tech 2G/2Ch`, Next Atk +2P, OC +1P), *Volt Uppercut* (`1C 4P/2G/2Ch`, OC +2P), *Core Slam* (`3C 8P/3G/1Ch`, Sync `[Hex]` -1 Cost), *Iron Stance* (`0C Tech 3G/1Ch`, Shield 3; Counter 2 dmg), *Scrap Toss* (`0C 3P/2G/2Ch`, Sync `[Brawl]` +2P), *Reactor Vent* (`0C Tech 2G/2Ch`, +1 Hex Chg & Shield 1; OC +2 Shield), *Concussive Hook* (`1C 5P/3G/1Ch`, On-Hit +1 Sig tax), *Overdrive Meteor* (`2C 5P/2G/2Ch`, OC +3P), plus Common *Stitched Med-Kit*. (Extra pool card: *Kinetic Brace*.)

### Hero 2: Kade, Nightwire Blade (`Shadow` / `Chem`)
- **Signature — Flicker Cut (Cost 1, 1/Turn, Attack):** **1 Power** (**Ignores Shield**). **On-Hit:** Peek top of Deck; may Channel to bottom (triggers **Overclock**).
- **Starter Deck (×2 each):** *Monowire Slash* (`0C 3P/3G/1Ch`, Sync `[Shadow]` +2P), *Nerve Strike* (`1C 3P/3G/1Ch`, On-Hit random discard), *Mirage Riposte* (`0C Tech 3G/1Ch`, Shield 3; Counter +1G & 2 dmg), *Chem-Injector* (`0C Tech 2G/2Ch`, +1 Chem Chg; OC Next Atk +2P), *Venomed Twin-Cut* (`1C 3P/2G/2Ch`, On-Hit 1 bonus dmg; OC +2P), *Shadow Step* (`0C 3P/2G/2Ch`, Chambered Shield 2), *Throat Seeker* (`2C 6P/3G/1Ch`, On-Hit +2 dmg if enemy <= 12 HP), *Smoke Screen* (`0C Tech 3G/2Ch`, Shield 2; Counter +1G), *Toxin Surge* (`2C 5P/2G/2Ch`, Sync `[Chem]` +2P; OC +2P), *Neural Tap* (`2C Tech 2G/2Ch`, Draw 2), *Execution Wire* (`2C 7P/3G/1Ch`, Chambered +2P), plus Common *Street Jab*. (Extra pool card: *Quickdraw Lunge*.)

### Hero 3: Lyra, Spark Alchemist (`Hex` / `Chem`)
- **Signature — Arcane Volley (Cost 1, 1/Turn, Attack):** **1 Power** (`+1 Power` per card Channeled this turn, up to `3 Power`).
- **Starter Deck (×2 each):** *Spark Bolt* (`0C 3P/3G/1Ch`, Spell-Weave +2P), *Volatile Flask* (`1C 4P/2G/2Ch`, OC +2P), *Catalyst Surge* (`0C Tech 2G/2Ch`, +1 Chem Chg; OC Draw 1), *Aether Siphon* (`2C 4P/3G/1Ch`, On-Hit Draw 1), *Prism Barrier* (`1C Tech 3G/1Ch`, Shield 2 & Draw 1), *Acid Arc* (`1C 4P/3G/1Ch`, On-Hit 1 bonus dmg), *Coil Overcharge* (`0C Tech 2G/2Ch`, +1 Hex Chg; OC Shield 2), *Shimmer Burst* (`0C Tech 2G/2Ch`, Restore 2 HP & Next Atk +2P; OC +1P), *Plasma Barrage* (`2C 6P/2G/2Ch`, Spell-Weave +2P; OC +2P), *Neuro-Solvent* (`2C 5P/2G/2Ch`, On-Hit +1 Sig tax; OC +2P), *Singularity Cannon* (`3C 8P/3G/1Ch`, Sync `[Chem]` -1 Cost), plus Common *EMP Scrambler*. (Extra pool card: *Static Recoil*.)

### Hero 4: Vane, Pit Sovereign (`Brawl` / `Shadow`)
- **Signature — Grudge Hook (Cost 2, 1/Turn, Attack):** **3 Power** (**Revenge:** `4 Power` if you took HP damage last turn).
- **Starter Deck (×2 each):** *Sucker Punch* (`0C 3P/3G/1Ch`, Chambered +2P), *Bloodied Knuckles* (`0C 3P/3G/1Ch`, Revenge +1P), *Pit Clinch* (`1C 4P/3G/1Ch`, On-Hit Shield 2), *Blackout Slam* (`2C 7P/3G/1Ch`, On-Hit Scrap Chamber), *Counter-Grapple* (`0C Tech 3G/1Ch`, Shield 2; Counter Flush Chamber & 1 dmg), *Adrenaline Spike* (`0C Tech 2G/2Ch`, Next Atk +2P, OC +1P), *Shadow Feint* (`0C Tech 2G/2Ch`, Shield 2; Counter +1G & 1 dmg), *Jawbreaker* (`1C 4P/2G/2Ch`, OC +2P), *Ambush Garrote* (`2C 5P/2G/2Ch`, Chambered -1 Cost; OC +2P), *Vendetta Lariat* (`2C 5P/2G/2Ch`, Revenge +2P; OC +2P), *Kingmaker Blow* (`3C 8P/3G/1Ch`, Sync `[Shadow]` -1 Cost), plus Common *Smuggler's Cache*. (Extra pool card: *Ring Control* — `0C Tech 2G/2Ch`, Flush Chamber & Shield 2.)

### Universal Common Card Pool (Any Hero)

| Card | Type | Cost | Pwr | Grd | Chg | Effect |
|---|---|---|---|---|---|---|
| Street Jab | Attack | 0 | 3 | 3 | 1 | **On-Hit:** Next Attack this turn gets +1 Power. |
| EMP Scrambler | Technique | 0 | — | 2 | 2 | Strip enemy Shield & gain **Shield 2**. **Overclock:** Draw 1 card. |
| Stitched Med-Kit | Technique | 0 | — | 2 | 2 | Restore 3 HP (up to 20). **Overclock:** +1 HP restored per stack. |
| Scrap Buckler | Technique | 0 | — | 3 | 1 | Gain **Shield 2**. **Chamber Counter:** +1 Guard. |
| Smuggler's Cache | Technique | 2 | — | 2 | 2 | Draw 2 cards. |
| Cheap Shot | Attack | 1 | 4 | 3 | 1 | **On-Hit:** Enemy Signature costs +1 next turn. |
| Mercenary Cleaver | Attack | 2 | 6 | 3 | 1 | **Chambered:** +1 Power. |
| Unstable Core | Attack | 2 | 5 | 2 | 2 | **Overclock:** +2 Power permanently. |

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Base card value | 3 | points/card | Blocking vs. attacking EV (`3 Guard` breakpoint) |
| Charge values | 1–2 | Charge | Ratio of 2-Charge fuel cards per deck (`10–12` of `24`) |
| Max Overclock stacks | 2 | stacks/card | Keeps Cycle 2 decisive without unbounded stalls |
| Target Hero WR band | 48–52 | % | Advisory target window audited via `tools/balance_profiler.gd` |

## Edge cases

- **Spending mixed Style Charge on `Sync`:** Spend 1 matching `[Style]` Charge automatically if available; otherwise spend Common/off-style Charge first to preserve `Sync` pips for later cards in the same turn.
- **Common Charge:** Channeling a `Common` card generates untyped Charge that pays generic costs and Hero Signatures, never triggering `[Style]` Sync.

## Open questions

- `[ASSUMPTION]` **3-Charge cards:** Keeping Charge strictly `1` or `2` keeps math tight; revisit only if `4+` Cost build-around cards are introduced in M3.

## History

- 2026-12-03: added Heroes 3 & 4 (*Lyra*, *Vane*), 8 **Common** cards, and `balance-auditor` tuning (`Sera 50.5%`, `Kade 50.3%`, `Lyra 48.5%`, `Vane 50.7%` over 4,800 matches, D-010, D-011).
- 2026-12-03: renamed Pitch → Channel (D-009) and clarified *Surge Cell* does not trigger Sync (D-008).
- 2026-12-02: implemented & balance-tuned *Sera* and *Kade* in M1.
