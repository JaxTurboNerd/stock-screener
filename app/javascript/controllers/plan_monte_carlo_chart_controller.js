import { Controller } from "@hotwired/stimulus"
import { Chart, registerables } from "plan_charts"

Chart.register(...registerables)

export default class extends Controller {
  static values = { seriesId: String }

  connect() {
    try {
      this.series = this.readJson(this.seriesIdValue)
      if (!Array.isArray(this.series)) this.series = []
      this.renderChart()
      this.bindThemeRefresh()
    } catch (e) {
      console.error("plan-monte-carlo-chart failed to render", e)
      this.showFallback(e)
    }
  }

  disconnect() {
    if (this.chart) this.chart.destroy()
    this.unbindThemeRefresh()
  }

  renderChart() {
    const labels = this.series.map((r) => r.year)
    const p10 = this.series.map((r) => r.p10)
    const p50 = this.series.map((r) => r.p50)
    const p90 = this.series.map((r) => r.p90)

    const dark = this.isDark()
    const tick = dark ? "#94a3b8" : "#64748b"
    const grid = dark ? "rgba(148,163,184,0.18)" : "rgba(148,163,184,0.15)"
    this.chart = new Chart(this.element, {
      type: "line",
      data: {
        labels,
        datasets: [
          { label: "P90", data: p90, borderColor: "transparent", backgroundColor: "rgba(16,185,129,0.14)", pointRadius: 0, fill: "+1", tension: 0.25 },
          { label: "P10", data: p10, borderColor: "rgba(244,63,94,0.45)", backgroundColor: "rgba(244,63,94,0.08)", pointRadius: 0, fill: false, tension: 0.25, borderWidth: 1.5 },
          { label: "P50 (median)", data: p50, borderColor: "#38bdf8", backgroundColor: "rgba(56,189,248,0.08)", borderWidth: 2.5, pointRadius: 0, fill: false, tension: 0.25 }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { mode: "index", intersect: false },
        plugins: {
          legend: { display: false },
          tooltip: {
            callbacks: {
              label: (ctx) => `${ctx.dataset.label}: ${this.currency(ctx.parsed.y)}`
            }
          }
        },
        scales: {
          x: { grid: { display: false }, ticks: { maxTicksLimit: 10, color: tick } },
          y: { grid: { color: grid }, ticks: { color: tick, callback: (v) => this.compact(v) } }
        }
      }
    })
  }

  readJson(id) {
    const el = document.getElementById(id)
    if (!el) return []
    try { return JSON.parse(el.textContent || "[]") } catch (_) { return [] }
  }

  currency(v) { return new Intl.NumberFormat("en-US", { style: "currency", currency: "USD", maximumFractionDigits: 0 }).format(Number(v || 0)) }
  compact(v) {
    const n = Number(v || 0); const abs = Math.abs(n)
    if (abs >= 1000000) return `$${(n/1000000).toFixed(1)}M`
    if (abs >= 1000) return `$${Math.round(n/1000)}k`
    return `$${n}`
  }

  isDark() {
    return document.documentElement.classList.contains("dark") || window.matchMedia?.("(prefers-color-scheme: dark)").matches
  }

  bindThemeRefresh() {
    this._themeRefresh = () => this.refreshTheme()
    this._media = window.matchMedia?.("(prefers-color-scheme: dark)")
    this._media?.addEventListener?.("change", this._themeRefresh)
    this._themeObserver = new MutationObserver(this._themeRefresh)
    this._themeObserver.observe(document.documentElement, { attributes: true, attributeFilter: ["class"] })
  }

  unbindThemeRefresh() {
    if (this._media && this._themeRefresh) this._media.removeEventListener?.("change", this._themeRefresh)
    if (this._themeObserver) this._themeObserver.disconnect()
  }

  refreshTheme() {
    if (!this.chart) return
    const dark = this.isDark()
    const tick = dark ? "#94a3b8" : "#64748b"
    const grid = dark ? "rgba(148,163,184,0.18)" : "rgba(148,163,184,0.15)"
    this.chart.options.scales.x.ticks.color = tick
    this.chart.options.scales.y.ticks.color = tick
    this.chart.options.scales.y.grid.color = grid
    this.chart.update("none")
  }

  showFallback(e) {
    const el = this.element?.parentElement
    if (!el) return
    const msg = document.createElement("p")
    msg.className = "mt-2 text-sm text-rose-600"
    msg.textContent = `Chart unavailable: ${e.message}`
    el.appendChild(msg)
  }
}
