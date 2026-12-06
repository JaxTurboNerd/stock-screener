# ProjectionLab + Boldin Dashboard Replication Plan

## Purpose
Research summary and front-end plan for replicating the dashboard experiences of **ProjectionLab** and **Boldin (formerly NewRetirement)** DIY retirement planning tools, adapted to this Rails app (`stock-screener`).

- **Scope (this document):** dashboard/UI replication plan and open questions only.
- **Non-goal (for now):** no code changes; no commitment to projection-math implementation.
- **Date:** 2026-12-05 (updated with v1 decisions)
- **Sources (public pages):** projectionlab.com, projectionlab.com/monte-carlo, projectionlab.com/cash-flow, boldin.com/retirement/how-it-works/, boldin.com/planner/ (and related Boldin marketing pages).

## Decisions locked (v1)
- **Primary dashboard muse:** ProjectionLab (analytics-dense, chart-first, year-by-year drilldown).
- **Canonical reference screen:** ProjectionLab **main Plan overview** (net worth + selected-year details).
- **V1 data approach:** Demo/mock data only (no real projection engine in v1).
- **Demo persona:** "Smith Household" (defined below).
- **Charting library:** **Chart.js + `chartjs-chart-sankey`** (via importmap).
- **Nav/product direction:** `/plan` becomes the **home/root** (replaces retirement placeholder); keep `/analysis`.
- **Dummy-data hosting (updated):** Store the canonical demo JSON **in the project folder** (versioned with the app). Do **not** require Docker for v1.
  - **Default:** Rails reads local demo JSON from the repo: `config/demo/plan_demo.json`.
  - **Optional (future/override):** if `RETIREMENT_DATA_URL` is set, Rails may fetch demo JSON from that endpoint (e.g., the `retirement_data` Docker container serving the same payload). Local file remains the fallback.
- **Labels/market:** US labels (401k, IRA, Roth IRA, Social Security, Medicare/taxes as applicable).
- **Overview density:** Sankey + Monte Carlo included on the **same main overview page** (one view), with year selection synced across panels.

## Current app context (relevant)
- Rails 8.1 / Hotwire (Turbo + Stimulus) / Tailwind CSS / Propshaft / importmap (no JS bundler).
- Routes today: `root` -> `retirement_calculators#index` ("Retirement" placeholder), `/analysis`.
- Layout: left sidebar nav (`shared/_navbar`) + main content area; light/dark mode classes already present.
- No charting library currently included.
- `httparty` is already in the Gemfile (useful later if the optional remote endpoint is used).

This means the dashboard can be built server-rendered with Turbo Frames/partials and small Stimulus controllers, adding Chart.js via importmap.

---

## 1) Research findings

### 1.1 ProjectionLab (projectionlab.com) — primary muse
**Product feel:** analytics-dense, chart-first "living model" of whole-life finances. Highly interactive and scenario-driven.

**Dashboard / visualization modules (confirmed from public pages):**
- **Net worth over time (primary view):** history + forecast chart, with a selected-year summary/metrics panel; milestone markers on the timeline.
- **Cash flow / Sankey:** "where your money goes" for a selected year (inflows/outflows: income, savings, withdrawals, taxes, spending, debt, etc.); shows how cash flow changes across phases (accumulation -> drawdown).
- **Monte Carlo / Chance of Success:** success percentage, fan chart of outcome range, historical/Monte Carlo trials, drill into individual trials and return sequences.
- **Stress testing / historical backtesting:** backtest plans against real historical data; compare starting years.
- **Tax analytics / estimation:** detailed yearly tax estimates and analytics (marketed as a core module).
- **Progress tracking:** journal/visualize actual progress over time vs. initial projections.
- **Estate / legacy:** net legacy and estate-tax modeling (marketed module).
- **Milestones / life timeline:** define and visualize milestones (FI, retirement, travel, college, etc.) and their likelihood/timing.

**UX traits to replicate:**
- Drill into **each simulated year** (year selection drives detail panels).
- Compare trade-offs/scenarios; configurable assumptions (returns, inflation, withdrawals, account types, tax settings).
- "Spectrum of possible outcomes" visualization (fan/band), not just a single line.
- Dense but legible financial data; strong numeric presentation.

### 1.2 Boldin / NewRetirement (boldin.com) — secondary reference
**Product feel:** guided DIY planning with coaching/insights layered on top of a comprehensive forecast.

**Confirmed flow/capabilities:** 4-step process (get organized -> see where you stand -> explore what-ifs -> track progress); personalized forecast; insights/digital coach alerts; what-if scenarios; Monte Carlo / Roth conversion explorer / tax projections (tiered). 

**Secondary traits for later phases:** guided onboarding, plan-readiness/health score, actionable insights, household/goal orientation.

**Limitation:** in-app dashboard screens were not directly accessible from public pages; Boldin details combine confirmed marketing/flow with common DIY-planner patterns. Validate against real screenshots/account before pixel-level replication.

---

## 2) V1 recommendation (ProjectionLab main Plan overview)

### 2.1 V1 screens
Keep v1 to **one primary screen** (main Plan overview) with section-level completeness. Cash flow and Monte Carlo are included as panels on the overview (not separate routes required for v1) to stay faithful to "main Plan overview".

| V1 screen | Priority | Purpose | ProjectionLab analog |
|---|---|---|---|
| **A. Plan Overview Dashboard** (`/plan`, root) | Must-have | Main dashboard: KPIs, net worth projection, selected-year inspector, cash flow (Sankey + table), Monte Carlo/risk summary, assumptions | PL "Plan" main overview |
| **B. Cash Flow detail tab/section** (same page, lower section or Turbo Frame tab) | Must-have | Sankey + category breakdown for selected year | PL Cash Flow panel |
| **C. Monte Carlo detail tab/section** (same page) | Recommended | Success %, outcome fan chart, P10/P50/P90, depletion note | PL Monte Carlo panel |

**Not in v1 (defer):** setup/onboarding wizard, real account linking/import, progress tracking (actuals vs projected), detailed tax optimizer/Roth conversion tool, estate planner, custom scenario editor, auth/multi-plan persistence beyond demo.

### 2.2 Recommended v1 metrics (industry-accepted)

#### A. Plan outcome / health KPIs (top cards)
| Metric | Why it matters (industry-accepted) | Demo display example |
|---|---|---|
| **Chance of Plan Success** (%) | Headline retirement-risk metric; % of simulations where funds last to end of plan (PL core metric) | 88% (Good) |
| **Projected Net Worth at Retirement** | Core wealth milestone; anchors the plan | $2.4M at age 65 |
| **Projected Net Worth at End of Plan** (age 95) | Shows whether plan preserves/consumes wealth; legacy proxy | $1.1M at age 95 |
| **Retirement Age / Years to Go** | Primary planning target | Age 65 (12 years) |
| **Annual Retirement Spending** | Spending drives viability; shown as planned annual spend | $110k/yr |

#### B. Net worth & projection (main chart)
| Metric | Why it matters | Notes |
|---|---|---|
| **Net worth over time** (assets - liabilities) | Foundational retirement metric | Area/line chart, history + projection |
| **Assets vs. liabilities** | Debt drag / composition context | Toggleable or stacked series |
| **Milestone markers** | Connects money to life events (PL signature) | Retire, Social Security, mortgage payoff |
| **P10 / P50 / P90 net worth band** | Outcome range; communicates uncertainty | Fan/band overlay (from demo Monte Carlo series) |
| **Selected-year net worth / age** | Year drilldown (PL signature) | Inspector panel |

#### C. Selected-year inspector (right rail / detail panel)
| Metric | Why it matters | Notes |
|---|---|---|
| **Year / age** | Context anchor | Synced from chart hover/click |
| **End-of-year net worth** | Point-in-time outcome | |
| **Income (total + key sources)** | Inflow context | Salary/SS/pension/withdrawals |
| **Total spending** | Outflow context | |
| **Taxes (total / effective rate)** | Tax drag visibility | |
| **Savings or portfolio withdrawals** | Accumulation vs drawdown signal | Signed value |
| **Key events/milestones** | Explains inflections | "Retirement starts", "Social Security begins" |

#### D. Cash flow (selected year)
| Metric | Why it matters (industry-accepted) | Notes |
|---|---|---|
| **Gross income** | Inputs to savings/taxability | Sankey source |
| **Retirement income sources** (SS, pension, withdrawals) | Retirement paycheck picture | Sankey source in retirement years |
| **Total taxes (effective tax rate %)** | Major outflow; affects sustainability | Show % and $ |
| **Total spending** (essential + discretionary) | Core budget metric | Category breakdown |
| **Savings / contributions** | Wealth-building rate | |
| **Net cash flow / surplus-deficit** | Immediate sustainability signal | Positive/negative indicator |
| **Savings rate** (% of gross income) | Common benchmark (15-20%+ target) | KPI/table row |

#### E. Retirement readiness / drawdown
| Metric | Why it matters (industry-accepted) | Notes |
|---|---|---|
| **Spending coverage ratio** | % of planned spending covered by income sources. Common planning benchmark (70-85% replacement target context) | e.g., 102% covered |
| **Initial withdrawal rate** | First-year withdrawal / portfolio at retirement; compare to 4% rule benchmark | e.g., 3.8% |
| **Safe-spend / annual surplus or gap** | Plain-language affordability signal | +$8k/yr surplus |
| **Portfolio depletion age / "funds last to age X"** | Intuitive longevity metric | e.g., "Funds last to 95+" |

#### F. Risk / Monte Carlo
| Metric | Why it matters (industry-accepted) | Notes |
|---|---|---|
| **Success probability** | % of trials with money remaining at end of plan | Primary metric |
| **Depletion probability** | Complement of success | 12% |
| **Percentile outcomes (P10/P50/P90)** | Standard Monte Carlo reporting; downside/median/upside | Fan chart + table |
| **Median ending balance** | Expected legacy/end-state | P50 at age 95 |
| **Downside scenario note** | Sequence-of-returns risk made concrete | "Worst 10% deplete by age 83" (demo) |

#### G. Assumptions (visible, read-only in v1)
Display: inflation rate, expected return (nominal/real), retirement age, end-of-plan age, withdrawal strategy label, tax mode label, demo persona name. These make demo numbers interpretable.

### 2.3 Demo persona (Smith Household) — fixture baseline
Use one coherent household so metrics tell a realistic story.

- **Household:** Smith Household — couple, both age 38 (born 1988), 1 child.
- **Location/tax mode:** US (generic federal/state placeholder label only; no real tax engine).
- **Income:** $185,000/yr combined; assumed 2% annual growth until retirement.
- **Current net worth:** ~$620,000
  - Retirement accounts: $420,000
  - Taxable brokerage: $90,000
  - Home equity: $160,000
  - Debt: -$50,000
- **Savings:** $42,000/yr (~23% savings rate).
- **Retirement target:** age 65 (year 2053).
- **Planned retirement spending:** $110,000/yr in today's dollars.
- **Assumptions (demo):** 6.5% nominal return, 2.8% inflation, 4% initial withdrawal reference, end-of-plan age 95.
- **Demo result shape:** ~88% success, ~3.8% initial withdrawal rate, median funds last to 95, worst-10% depletion around age 83 (tune for "good but not perfect").

### 2.4 Main Plan Overview — v1 screen spec (canonical)

**Page:** `/plan` (root). Title area: "Plan Overview" + "Smith Household (Demo)".
**Layout:** 12-column responsive Tailwind grid inside existing main content area. Max content width should remain comfortable on large screens (`max-w-[1600px]` or similar).

```text
+----------------------------------------------------------------------------------+
| Top bar: [Plan: Smith Household Demo v] [Scenario: Base] [To age: 95] [Demo]    |
|          Assumptions: 6.5% return / 2.8% inflation / retire 65     [Reset demo] |
+----------------------------------------------------------------------------------+
| KPI: Success  | Net Worth @65 | Net Worth @95 | Yrs to Retire | Spending/Year  |
| 88% Good      | $2.4M         | $1.1M         | 12 yrs        | $110k/yr       |
+----------------------------------------------------------------------------------+
| Net Worth Projection (8 cols)                    | Selected Year (4 cols)        |
| [line/area chart: assets/liab/net + P10-P90]    | 2036 (age 48)                 |
|  milestone markers: retire / SS / mortgage       | Net worth: $1.05M             |
|  hover/click year cursor ---------------------  | Income: $205k                 |
|                                                  | Spending: $98k                |
|                                                  | Taxes: $41k                   |
|                                                  | Savings: $46k                 |
|                                                  | Events: -                     |
+----------------------------------------------------------------------------------+
| Cash Flow (Sankey) (7 cols)                      | Cash Flow Table (5 cols)      |
| [Sankey for selected year]                       | Income        $205k           |
| Sources -> Taxes/Spend/Save/Debt                 | Taxes        -$41k            |
|                                                  | Spending     -$98k            |
|                                                  | Saving/Debt  -$46k            |
|                                                  | Net surplus   $20k            |
|                                                  | Savings rate  22%  Eff tax 20%|
+----------------------------------------------------------------------------------+
| Monte Carlo / Risk (7 cols)                      | Assumptions & Insights (5)    |
| Success 88%  | Depletion risk 12%                | Assumptions (read-only)       |
| [fan chart P10/P50/P90 or percentile bars]      | - Return 6.5% nominal         |
| P10 age-95: -$120k  P50: $1.1M  P90: $3.4M       | - Inflation 2.8%              |
| "Worst 10% deplete around age 83"                | - Retire 65, end 95           |
|                                                  | Insights:                     |
|                                                  | [!] Withdrawal rate 3.8%      |
|                                                  | [ok] Savings rate 23%         |
|                                                  | [i] SS starts age 67          |
+----------------------------------------------------------------------------------+
```

**Interaction behavior (v1):**
- Hover/click on net worth chart sets `selectedYear`.
- `selectedYear` updates: year inspector, Sankey, cash-flow table, and year label (via Stimulus custom event or shared controller state).
- Monte Carlo band can be toggled on/off.
- All data loads from local demo JSON (no client-side simulation engine).

### 2.5 Component / file plan (recommended)

**Routes/controllers**
- `root "plans#show"` (or `plans#overview`) — main Plan overview.
- `get "/plan", to: "plans#show", as: :plan` (canonical).
- Keep `get "analysis"...` and existing analysis routes.
- Optional: `get "/plan/year/:year"` Turbo Frame endpoint for year inspector/cash-flow partial refresh (only if needed; can also be client-side from embedded JSON).

**View structure**
- `app/views/plans/show.html.erb` — page shell.
- `app/views/plans/_top_bar.html.erb`
- `app/views/plans/_kpi_cards.html.erb`
- `app/views/plans/_net_worth_chart.html.erb`
- `app/views/plans/_year_inspector.html.erb`
- `app/views/plans/_cash_flow_sankey.html.erb`
- `app/views/plans/_cash_flow_table.html.erb`
- `app/views/plans/_monte_carlo_summary.html.erb`
- `app/views/plans/_assumptions_insights.html.erb`
- `app/views/shared/charts/_chart_canvas.html.erb` (optional generic wrapper)

**Stimulus controllers**
- `chart_controller.js` — line/fan chart (Chart.js) init/update, resize, dark/light palette.
- `sankey_controller.js` — Chart.js + chartjs-chart-sankey render/update.
- `plan_dashboard_controller.js` (or `year_cursor_controller.js`) — owns `selectedYear`, listens for chart click/hover, dispatches updates to inspector/Sankey/table.

**Data/service**
- `app/services/plan/demo_data_loader.rb` (name TBD) — loads demo JSON from local project file by default; if `RETIREMENT_DATA_URL` is set, fetches remote JSON via `HTTParty` and falls back to local file on failure (optional).
- `config/demo/plan_demo.json` — canonical demo payload (versioned).

### 2.6 Charting setup (Chart.js + sankey plugin)
- Pin/import via importmap: `chart.js` (and required modules) + `chartjs-chart-sankey`.
- Register Sankey controller/elements in the Chart.js registration used by Stimulus controllers.
- Keep chart config in Stimulus controllers; pass data via `data-*-value` attributes (JSON) or `<script type="application/json">` tags read by the controller.
- Use `Intl.NumberFormat` for currency/percent axis ticks and tooltips.

### 2.7 Demo-data integration (local-first)

**Decision:** local project JSON is the canonical source for v1 demo data. Docker is not required.

**Canonical file (recommended):** `config/demo/plan_demo.json`
- Versioned in git with the app.
- Easy to review/edit.
- Usable by Rails, tests, and (later) by a static Docker server if desired.

**Rails loading contract (recommended):**
1. If `RETIREMENT_DATA_URL` is present, attempt `GET` via `HTTParty` and parse JSON.
2. Otherwise (or on fetch/parse failure in dev), read `config/demo/plan_demo.json`.
3. Normalize to the view-model shape below and pass to the view.

This keeps v1 simple while preserving the optional service-boundary path (`retirement_data` container can serve the same `plan.json` later).

**View model (target JSON shape) — Rails should normalize to this:**
```json
{
  "plan": {
    "name": "Smith Household Demo",
    "persona": "Couple, age 38, 1 child",
    "currency": "USD",
    "assumptions": { "nominal_return": 0.065, "inflation": 0.028, "retirement_age": 65, "end_age": 95, "withdrawal_rule": "4% rule reference" }
  },
  "milestones": [
    { "year": 2053, "age": 65, "label": "Retirement" },
    { "year": 2055, "age": 67, "label": "Social Security" }
  ],
  "summary": {
    "success_rate": 0.88,
    "net_worth_at_retirement": 2400000,
    "net_worth_end": 1100000,
    "years_to_retirement": 12,
    "annual_spending_retirement": 110000,
    "withdrawal_rate": 0.038,
    "spending_coverage_ratio": 1.02,
    "savings_rate": 0.23
  },
  "series": {
    "net_worth": [
      { "year": 2026, "age": 38, "assets": 670000, "liabilities": 50000, "net": 620000, "p10": 580000, "p50": 620000, "p90": 660000 }
    ],
    "cash_flow": {
      "2026": {
        "inflows": [{ "label": "Salary", "value": 185000 }],
        "outflows": [{ "label": "Taxes", "value": 41000 }, { "label": "Spending", "value": 98000 }, { "label": "Savings", "value": 42000 }]
      }
    }
  },
  "insights": [
    { "severity": "warning", "title": "Withdrawal rate near 4%", "message": "Initial withdrawal rate is 3.8%.", "year": 2053 }
  ]
}
```
*Note:* the canonical local file should follow this shape; if a remote source is used later, the loader should map its fields to this contract.

### 2.8 Phased rollout
1. **Phase 1 (MVP):** `/plan` root overview with local demo JSON + loader, KPI cards, net worth chart, year inspector, milestones, assumptions panel.
2. **Phase 1b:** Add Sankey cash flow + cash-flow table + year sync.
3. **Phase 1c:** Add Monte Carlo fan chart + success/risk metrics and downside note.
4. **Phase 2:** Scenario compare (base vs conservative/optimistic), insights rules, setup wizard.
5. **Phase 3:** Real projection engine, persistence, progress tracking, taxes/optimization.

### 2.9 Build checklist (Phase 1)
- [ ] Create canonical demo payload at `config/demo/plan_demo.json` (Smith Household, full series).
- [ ] Add `Plan::DemoDataLoader` (local file default; optional `RETIREMENT_DATA_URL` remote override/fallback).
- [ ] Add `/plan` route and make it `root`; update navbar active state.
- [ ] Pin Chart.js + chartjs-chart-sankey in importmap.
- [ ] Build Overview page shell + top bar + KPI cards.
- [ ] Build net worth Chart.js line chart with milestone markers.
- [ ] Build selected-year inspector and year-cursor sync.
- [ ] Build Sankey cash-flow panel + cash-flow table.
- [ ] Build Monte Carlo summary panel (P10/P50/P90 + success rate).
- [ ] Build assumptions/insights panel.
- [ ] Verify dark mode, responsive layout, and no-JS graceful fallback (tables/KPIs still render).
- [ ] Add basic controller/view tests for `/plan` rendering with fixture data.

---

## 3) Open questions (remaining, implementation-time)

1. **US label set (detail level):** which US account/income labels should appear in v1 demo data? Suggested defaults: `401(k)`, `Roth IRA`, `Traditional IRA`/Brokerage, `Social Security`, `Pension` (optional), `Medicare` (label only), federal/state taxes.
2. **Optional Docker later:** if you later want the `retirement_data` container to serve this same JSON over HTTP, reuse the same payload/contract and set `RETIREMENT_DATA_URL` (no UI change needed).

## 4) Recommended immediate next step
Create the canonical `config/demo/plan_demo.json` payload (Smith Household, US labels, full net-worth/cash-flow/Monte Carlo series) and implement **Phase 1** (Overview dashboard on `/plan`) using local demo data. Confirm the US label detail set in question 1 before finalizing fixture field names.
