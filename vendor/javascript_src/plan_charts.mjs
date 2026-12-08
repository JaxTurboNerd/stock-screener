import { Chart, registerables } from "chart.js"
import { SankeyController, Flow } from "chartjs-chart-sankey"

Chart.register(...registerables)

export { Chart, registerables, SankeyController, Flow }
