function (element, widget, data) {
  const explorer = element.closest("#daly-explorer");
  const field = name => explorer.querySelector("#daly-" + name);
  const fields = ["view", "year", "sex", "age", "unit"];
  const rows = data.anio.map((year, i) => ({
    year, age: data.edad[i], sex: data.sexo[i], view: data.vista[i],
    code: data.codigo[i], cause: data.causa[i], daly: data.daly[i], tasa: data.tasa[i]
  }));
  const number = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 1 });
  const colors = {
    infections: "#b95437",
    chronic: "#26786e",
    injuries: "#79582c",
    cancer: "#264653"
  };
  const categoryLabels = {
    infections: "Transmisibles, maternas, neonatales y nutricionales",
    chronic: "No transmisibles",
    injuries: "Lesiones",
    cancer: "Tumores malignos"
  };

  function category(row) {
    if (row.view === "cancer") return "cancer";
    if (row.code < 600) return "infections";
    return row.code < 1510 ? "chronic" : "injuries";
  }

  function render() {
    const view = field("view").value;
    const year = Number(field("year").value);
    const sex = field("sex").value;
    const age = field("age").value;
    const unit = field("unit").value;
    const unitLabel = unit === "daly" ? "DALYs" : "DALYs por 100.000";
    const selected = rows.filter(row =>
      row.year === year && row.sex === sex && row.age === age && row.view === view
    ).sort((a, b) => b.daly - a.daly);
    const total = selected.reduce((sum, row) => sum + row[unit], 0);
    const share = row => total > 0 ? number.format(100 * row[unit] / total) + " %" : "—";
    const visible = selected.filter(row => row[unit] > 0);
    field("summary").textContent = visible.length
      ? number.format(total) + " " + unitLabel + " · Mayor carga: " +
        visible[0].cause + " (" + share(visible[0]) + ")"
      : "Sin valores positivos para esta selección.";
    const legend = Array.from(new Set(visible.map(category)), key => {
      const item = document.createElement("span");
      const dot = document.createElement("span");
      dot.style.backgroundColor = colors[key];
      dot.setAttribute("aria-hidden", "true");
      item.append(dot, categoryLabels[key]);
      return item;
    });
    field("legend").replaceChildren(...legend);

    const tableRows = selected.map(row => {
      const tr = document.createElement("tr");
      [row.cause, number.format(row.daly), number.format(row.tasa), share(row)].forEach(value => {
        const td = document.createElement("td");
        td.textContent = value;
        tr.append(td);
      });
      return tr;
    });
    field("table").replaceChildren(...tableRows);

    Plotly.react(element, [{
      type: "treemap",
      labels: visible.map(row => row.cause),
      parents: visible.map(() => ""),
      values: visible.map(row => row[unit]),
      customdata: visible.map(row => [number.format(row[unit]), share(row)]),
      hovertemplate: "<b>%{label}</b><br>%{customdata[0]} " + unitLabel +
        "<br>%{customdata[1]} de la vista<extra></extra>",
      textinfo: "label",
      textfont: { color: "#ffffff", size: 15 },
      pathbar: { visible: false },
      marker: {
        colors: visible.map(row => colors[category(row)]),
        line: { width: 2, color: "#ffffff" }
      },
      tiling: { pad: 2 }
    }], {
      margin: { l: 2, r: 2, t: 2, b: 2 },
      paper_bgcolor: "transparent",
      uniformtext: { minsize: 11, mode: "hide" }
    }, { responsive: true, displayModeBar: false });
  }

  fields.forEach(name => field(name).addEventListener("change", render));
  render();
}
