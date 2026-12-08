import { Controller } from "@hotwired/stimulus"
import { Chart, registerables } from "plan_charts"

Chart.register(...registerables)

export default class extends Controller {
  static values = { seriesId: String, milestonesId: String, selectedYear: Number }

  connect() {
    try {
      this.series = this.readJson(this.seriesIdValue)
      this.milestones = this.readJson(this.milestonesIdValue)
      if (!Array.isArray(this.series)) this.series = []
      this.renderChart()
      this.bindThemeRefresh()
    } catch (e) {
      console.error("plan-net-worth-chart failed to render", e)
      this.showFallback(e)
    }
  }

  disconnect() {
    if (this.chart) this.chart.destroy()
    this.unbindThemeRefresh()
  }

  setYear(event) {
    const year = Number(event?.detail?.year)
    if (!year || !this.chart) return
    this.selectedYearValue = year
    this.chart.update("none")
  }

  renderChart() {
    if (!this.element || this.series.length === 0) return
    const labels = this.series.map((r) => r.year)
    const net = this.series.map((r) => r.net)
    const assets = this.series.map((r) => r.assets)
    const liabilities = this.series.map((r) => r.liabilities)
    const p10 = this.series.map((r) => r.p10)
    const p90 = this.series.map((r) => r.p90)
    if (!this.hasSelectedYearValue && labels.length) this.selectedYearValue = labels[0]

    const selectedYearLine = {
      id: "selectedYearLine",
      afterDraw: (chart) => {
        const year = this.selectedYearValue
        const idx = chart.data.labels.indexOf(year)
        if (idx < 0) return
        const x = chart.scales.x.getPixelForValue(idx)
        const { top, bottom } = chart.scales.y
        const ctx = chart.ctx
        ctx.save()
        ctx.beginPath()
        ctx.strokeStyle = "rgba(100,116,139,0.7)"
        ctx.lineWidth = 1.5
        ctx.setLineDash([4, 4])
        ctx.moveTo(x, top)
        ctx.lineTo(x, bottom)
        ctx.stroke()
        ctx.restore()
      }
    }

    const milestonePlugin = {
      id: "milestones",
      afterDraw: (chart) => {
        const ctx = chart.ctx
        const { top } = chart.scales.y
        this.milestones.forEach((m) => {
          const idx = chart.data.labels.indexOf(m.year)
          if (idx < 0) return
          const x = chart.scales.x.getPixelForValue(idx)
          ctx.save()
          ctx.strokeStyle = "rgba(245,158,11,0.45)"
          ctx.lineWidth = 1
          ctx.beginPath()
          ctx.moveTo(x, top)
          ctx.lineTo(x, top + 14)
          ctx.stroke()
          ctx.fillStyle = "rgba(245,158,11,0.9)"
          ctx.font = "10px sans-serif"
          ctx.fillText(m.label, x + 3, top + 10)
          ctx.restore()
        })
      }
    }

    const dark = this.isDark()
    const grid = dark ? "rgba(148,163,184,0.18)" : "rgba(148,163,184,0.15)"
    const tick = dark ? "#94a3b8" : "#64748b"

    this.chart = new Chart(this.element, {
      type: "line",
      data: {
        labels,
        datasets: [
          { label: "P90", data: p90, borderColor: "transparent", backgroundColor: dark ? "rgba(148,163,184,0.16)" : "rgba(148,163,184,0.18)", pointRadius: 0, fill: "+1", tension: 0.25 },
          { label: "P10", data: p10, borderColor: "transparent", backgroundColor: dark ? "rgba(148,163,184,0.16)" : "rgba(148,163,184,0.18)", pointRadius: 0, fill: false, tension: 0.25 },
          { label: "Assets", data: assets, borderColor: "#38bdf8", backgroundColor: "rgba(56,189,248,0.08)", borderWidth: 2, pointRadius: 0, tension: 0.25 },
          { label: "Liabilities", data: liabilities, borderColor: "#fb7185", backgroundColor: "rgba(251,113,133,0.06)", borderWidth: 2, pointRadius: 0, tension: 0.25 },
          { label: "Net worth", data: net, borderColor: "#34d399", backgroundColor: "rgba(52,211,153,0.12)", borderWidth: 2.5, pointRadius: 0, tension: 0.25, fill: false }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { mode: "index", intersect: false },
        onClick: (_evt, _els, chart) => {
          const points = chart.getElementsAtEventForMode(_evt, "index", { intersect: false }, false)
          if (!points.length) return
          const year = chart.data.labels[points[0].index]
          window.dispatchEvent(new CustomEvent("plan-dashboard:year-changed", { detail: { year } }))
        },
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
          y: {
            grid: { color: grid },
            ticks: { color: tick, callback: (v) => this.compact(v) }
          }
        }
      },
      plugins: [selectedYearLine, milestonePlugin]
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
    const grid = dark ? "rgba(148,163,184,0.18)" : "rgba(148,163,184,0.15)"
    const tick = dark ? "#94a3b8" : "#64748b"
    this.chart.options.scales.x.ticks.color = tick
    this.chart.options.scales.y.ticks.color = tick
    this.chart.options.scales.y.grid.color = grid
    const [p90, p10] = this.chart.data.datasets
    const band = dark ? "rgba(148,163,184,0.16)" : "rgba(148,163,184,0.18)"
    if (p90) p90.backgroundColor = band
    if (p10) p10.backgroundColor = band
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
