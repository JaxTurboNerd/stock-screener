# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
pin "chart.js", to: "https://esm.sh/chart.js@4.4.7"
pin "chart.js/helpers", to: "https://esm.sh/chart.js@4.4.7/helpers"
pin "chartjs-chart-sankey", to: "https://esm.sh/chartjs-chart-sankey@0.14.0?external=chart.js,chart.js/helpers"
pin "@kurkle/color", to: "https://esm.sh/@kurkle/color@0.3.4"
