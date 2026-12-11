import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["selectedYearLabel", "cashFlowYear", "yearInspector", "cashFlowTable", "cashFlowSurplus", "cashFlowRates", "selectedEvent", "yearSlider", "yearValue"]
  static values = { selectedYear: Number }

  connect() {
    this.netWorth = this.readJson("plan-net-worth-data")
    this.cashFlow = this.readJson("plan-cash-flow-data")
    this.milestones = this.readJson("plan-milestones-data")
    if (!this.hasSelectedYearValue && this.netWorth.length > 0) {
      this.selectedYearValue = this.netWorth[0].year
    }
    this._onYearChanged = (event) => {
      const year = Number(event?.detail?.year)
      if (!year || year === this.selectedYearValue) return
      this.selectedYearValue = year
      this.render()
    }
    window.addEventListener("plan-dashboard:year-changed", this._onYearChanged)
    this.render()
  }

  disconnect() {
    if (this._onYearChanged) window.removeEventListener("plan-dashboard:year-changed", this._onYearChanged)
  }

  resetYear() {
    if (this.netWorth.length === 0) return
    this.selectedYearValue = this.netWorth[0].year
    this.render()
    this.dispatchYearChanged()
  }

  selectYear(event) {
    const year = Number(event?.detail?.year || event?.target?.value || event?.currentTarget?.dataset?.year)
    if (!year) return
    this.selectedYearValue = year
    this.render()
    this.dispatchYearChanged()
  }

  // Used by external calls if needed
  setYear(year) {
    this.selectedYearValue = Number(year)
    this.render()
  }

  render() {
    const year = this.selectedYearValue
    const cfYear = this.nearestCashFlowYear(year)
    if (this.hasSelectedYearLabelTarget) this.selectedYearLabelTarget.textContent = year
    if (this.hasCashFlowYearTarget) this.cashFlowYearTarget.textContent = cfYear ?? year
    if (this.hasYearValueTarget) this.yearValueTarget.textContent = year
    if (this.hasYearSliderTarget && Number(this.yearSliderTarget.value) !== Number(year)) this.yearSliderTarget.value = year

    const row = this.netWorth.find((r) => Number(r.year) === Number(year))
    const cf = cfYear ? (this.cashFlow[String(cfYear)] || this.cashFlow[cfYear]) : null
    const milestone = this.milestones.find((m) => Number(m.year) === Number(year))

    if (this.hasYearInspectorTarget && row) {
      const totals = (cf && cf.totals) || {}
      const fmtMoney = (v) => (v === undefined || v === null ? "—" : this.currency(v))
      const rows = [
        ["Age", row.age],
        ["Net worth", fmtMoney(row.net), true],
        ["Assets", fmtMoney(row.assets)],
        ["Liabilities", fmtMoney(row.liabilities)],
        ["Cash inflow", fmtMoney(totals.inflow)],
        ["Spending", fmtMoney(totals.spending)],
        ["Taxes", fmtMoney(totals.taxes)],
        ["Savings / surplus", fmtMoney(totals.savings ?? totals.surplus)],
      ]
      this.yearInspectorTarget.innerHTML = rows.map(([label, value, highlight]) => `
        <div class="flex items-center justify-between border-b border-slate-100 pb-2 dark:border-slate-800">
          <span class="text-slate-500 dark:text-slate-400">${label}</span>
          <span class="${highlight ? "font-semibold tabular-nums text-emerald-600 dark:text-emerald-400" : "font-medium tabular-nums text-slate-900 dark:text-slate-100"}">${value}</span>
        </div>
      `).join("") + `
        <div class="pt-1">
          <p class="text-slate-500 dark:text-slate-400">Event</p>
          <p class="mt-1 font-medium text-slate-900 dark:text-slate-100">${milestone ? `${milestone.label} (age ${milestone.age})` : "No milestone"}</p>
        </div>`
    }

    if (this.hasCashFlowTableTarget && cf) {
      const inflows = cf.inflows || []
      const outflows = cf.outflows || []
      const section = (title, items) => `
        <div>
          <h3 class="text-xs font-semibold uppercase tracking-wide text-slate-500 dark:text-slate-400">${title}</h3>
          <div class="mt-2 space-y-2">
            ${items.map((item) => `
              <div class="flex items-center justify-between text-sm">
                <span class="text-slate-700 dark:text-slate-300">${item.label}</span>
                <span class="font-medium tabular-nums text-slate-900 dark:text-slate-100">${this.currency(item.value)}</span>
              </div>`).join("") || `<p class="text-sm text-slate-500">No data</p>`}
          </div>
        </div>`
      this.cashFlowTableTarget.innerHTML = section("Inflows", inflows) + section("Outflows", outflows)
    }

    if (cf && cf.totals) {
      if (this.hasCashFlowSurplusTarget) this.cashFlowSurplusTarget.textContent = this.currency(cf.totals.surplus)
      if (this.hasCashFlowRatesTarget) {
        const sr = cf.totals.savings_rate != null ? this.percent(cf.totals.savings_rate) : "—"
        const tr = cf.totals.effective_tax_rate != null ? this.percent(cf.totals.effective_tax_rate) : "—"
        this.cashFlowRatesTarget.textContent = `${sr} / ${tr}`
      }
    } else {
      if (this.hasCashFlowSurplusTarget) this.cashFlowSurplusTarget.textContent = "—"
      if (this.hasCashFlowRatesTarget) this.cashFlowRatesTarget.textContent = "—"
    }
  }

  dispatchYearChanged() {
    window.dispatchEvent(new CustomEvent("plan-dashboard:year-changed", { detail: { year: this.selectedYearValue } }))
  }

  readJson(id) {
    const el = document.getElementById(id)
    const fallback = id.includes("milestones") || id.includes("net-worth") ? [] : {}
    if (!el) return fallback
    try { return JSON.parse(el.textContent || "null") ?? fallback } catch (_) { return fallback }
  }

  currency(value) {
    return new Intl.NumberFormat("en-US", { style: "currency", currency: "USD", maximumFractionDigits: 0 }).format(Number(value || 0))
  }

  percent(value) {
    return new Intl.NumberFormat("en-US", { style: "percent", maximumFractionDigits: 1 }).format(Number(value || 0))
  }

  cashFlowForYear(year) {
    const nearest = this.nearestCashFlowYear(year)
    return nearest ? (this.cashFlow[String(nearest)] || this.cashFlow[nearest] || null) : null
  }

  nearestCashFlowYear(year) {
    const years = Object.keys(this.cashFlow).map((y) => Number(y)).filter((n) => !Number.isNaN(n)).sort((a,b) => a-b)
    if (years.length === 0) return null
    let nearest = years[0]
    years.forEach((y) => { if (y <= year) nearest = y })
    return nearest
  }
}
