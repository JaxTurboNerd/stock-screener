import { Controller } from "@hotwired/stimulus"
import { Chart, registerables } from "chart.js"
import { SankeyController, Flow } from "chartjs-chart-sankey"

Chart.register(...registerables, SankeyController, Flow)

export default class extends Controller {
  static values = { cashFlowId: String, selectedYear: Number }

  connect() {
    try {
      this.cashFlow = this.readJson(this.cashFlowIdValue)
      this.renderChart()
    } catch (e) {
      console.error("plan-sankey-chart failed to render", e)
      this.showFallback(e)
    }
  }

  disconnect() {
    if (this.chart) this.chart.destroy()
  }

  setYear(event) {
    const year = Number(event?.detail?.year)
    if (!year) return
    const next = this.nearestYear(year)
    if (!next) return
    this.selectedYearValue = next
    this.renderChart()
  }

  renderChart() {
    const year = this.selectedYearValue
    const cf = this.cashFlowForYear(year)
    if (!cf) return

    const inflows = cf.inflows || []
    const outflows = cf.outflows || []
    const data = []
    inflows.forEach((inflow) => {
      outflows.forEach((outflow) => {
        // Proportional split: inflow * (outflow / totalOutflow)
        const totalOut = outflows.reduce((s, o) => s + Number(o.value || 0), 0) || 1
        const value = Number(inflow.value || 0) * (Number(outflow.value || 0) / totalOut)
        if (value > 0) data.push({ from: inflow.label, to: outflow.label, flow: value })
      })
    })

    const colors = {
      "Salary": "#0ea5e9",
      "Social Security": "#38bdf8",
      "401(k) Withdrawals": "#22c55e",
      "Roth IRA Withdrawals": "#10b981",
      "Brokerage Withdrawals": "#14b8a6",
      "Federal & State Taxes": "#f97316",
      "Housing & Debt": "#a78bfa",
      "Living Expenses": "#64748b",
      "Healthcare": "#f43f5e",
      "Healthcare / Medicare": "#f43f5e",
      "Travel / Discretionary": "#eab308",
      "401(k) Contributions": "#22c55e",
      "Roth IRA Contributions": "#10b981",
      "Brokerage Savings": "#14b8a6"
    }
    const getColor = (name) => colors[name] || "#94a3b8"

    const config = {
      type: "sankey",
      data: {
        datasets: [{
          label: `Cash Flow ${year}`,
          data,
          colorFrom: (c) => getColor(c.dataset.data[c.dataIndex].from),
          colorTo: (c) => getColor(c.dataset.data[c.dataIndex].to),
          colorMode: "gradient",
          borderWidth: 0,
          nodeWidth: 14,
          nodePadding: 14,
          size: "max"
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: { display: false },
          tooltip: {
            callbacks: {
              label: (ctx) => {
                const item = ctx.dataset.data[ctx.dataIndex]
                return `${item.from} → ${item.to}: ${this.currency(item.flow)}`
              }
            }
          }
        }
      }
    }

    if (this.chart) {
      this.chart.data = config.data
      this.chart.options = config.options
      this.chart.update()
    } else {
      this.chart = new Chart(this.element, config)
    }
  }

  readJson(id) {
    const el = document.getElementById(id)
    if (!el) return {}
    try { return JSON.parse(el.textContent || "{}") } catch (_) { return {} }
  }

  currency(v) { return new Intl.NumberFormat("en-US", { style: "currency", currency: "USD", maximumFractionDigits: 0 }).format(Number(v || 0)) }

  showFallback(e) {
    const el = this.element?.parentElement
    if (!el) return
    const msg = document.createElement("p")
    msg.className = "mt-2 text-sm text-rose-600"
    msg.textContent = `Chart unavailable: ${e.message}`
    el.appendChild(msg)
  }

  nearestYear(year) {
    const years = Object.keys(this.cashFlow).map((y) => Number(y)).filter((n) => !Number.isNaN(n)).sort((a,b) => a-b)
    if (years.length === 0) return null
    let nearest = years[0]
    years.forEach((y) => { if (y <= year) nearest = y })
    return nearest
  }

  cashFlowForYear(year) {
    const exact = this.cashFlow[String(year)] || this.cashFlow[year]
    if (exact) return exact
    const nearest = this.nearestYear(year)
    return nearest ? (this.cashFlow[String(nearest)] || this.cashFlow[nearest] || null) : null
  }
}
