function (element, widget, data) {
  const panel = element.closest("#cancer-comparator");
  const field = name => panel.querySelector("#cancer-" + name);
  const ids = ["year", "sex", "region"];
  const records = data.cancer;
  const causes = data.causas;
  const places = data.provincias;
  const causeIds = causes.cod_causa;
  const index = new Map(records.anio.map((year, i) => [
    [year, records.sexo[i], records.cod_prov[i], records.cod_causa[i]].join("|"), i
  ]));
  const number = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 2 });
  const integer = new Intl.NumberFormat("es-AR");

  function render() {
    const year = field("year").value;
    const sex = field("sex").value;
    const region = field("region").value;
    const columns = places.cod_prov.map((code, place) => ({ code, place }))
      .filter(({ code, place }) => code === "00" || region === "Todas" || places.region[place] === region)
      .map(({ code, place }) => {
        const ordered = causeIds.map(cause => index.get([year, sex, code, cause].join("|")))
          .sort((a, b) => records.tasa_ajustada[b] - records.tasa_ajustada[a]);
        const ranks = new Map();
        let rank = 0;
        let previous = null;
        ordered.forEach((i, pos) => {
          const rate = records.tasa_ajustada[i];
          if (rate !== previous) rank = pos + 1;
          ranks.set(records.cod_causa[i], { i, rank: records.defunciones[i] > 0 ? rank : null });
          previous = rate;
        });
        return { place, ranks, order: ordered.map(i => records.cod_causa[i]) };
      });
    const orderedCauses = columns[0].order;
    const cells = orderedCauses.map(cause => columns.map(({ ranks }) => ranks.get(cause)));
    const labels = orderedCauses.map(cause => {
      const i = causeIds.indexOf(cause);
      return causes.etiqueta[i] + " (" + causes.rango_cie10[i] + ")";
    });
    const ranks = cells.map(row => row.map(cell => cell.rank ?? causeIds.length + 1));
    const hover = cells.map((row, cause) => row.map(({ i, rank }, col) => [
      places.nombre_prov[columns[col].place], labels[cause],
      rank ?? "Sin defunciones", number.format(records.tasa_ajustada[i]),
      number.format(records.ic_inf[i]) + "–" + number.format(records.ic_sup[i]),
      integer.format(records.defunciones[i])
    ]));
    field("context").textContent = year + " · " + sex + " · " +
      (columns.length - 1) + " jurisdicciones y Total País";
    element.style.minWidth = Math.max(620, 260 + 40 * columns.length) + "px";

    Plotly.react(element, [{
      type: "heatmap",
      x: columns.map(({ place }) => places.nombre_corto[place]),
      y: labels,
      z: ranks,
      text: cells.map(row => row.map(cell => cell.rank ?? "—")),
      texttemplate: "%{text}",
      textfont: { color: "#122a33", size: 12 },
      customdata: hover,
      hovertemplate: "<b>%{customdata[0]}</b><br>%{customdata[1]}<br>Puesto: %{customdata[2]}" +
        "<br>Tasa ajustada: %{customdata[3]} por 100.000<br>IC 95 %: %{customdata[4]}" +
        "<br>Defunciones: %{customdata[5]}<extra></extra>",
      xgap: 2,
      ygap: 2,
      zmin: 1,
      zmax: causeIds.length + 1,
      colorscale: [[0, "#e76f51"], [0.22, "#f4a261"], [0.44, "#e9c46a"],
        [0.67, "#a9dbd1"], [0.88, "#70b8b1"], [0.999, "#70b8b1"], [1, "#dce3e5"]],
      showscale: false
    }], {
      margin: { t: 115, b: 20, l: 15, r: 15 },
      paper_bgcolor: "transparent",
      plot_bgcolor: "transparent",
      font: { color: getComputedStyle(panel).color },
      xaxis: { side: "top", tickangle: -45, automargin: true, type: "category" },
      yaxis: { autorange: "reversed", automargin: true, type: "category" }
    }, { responsive: true, displayModeBar: false });
  }
  ids.forEach(name => field(name).addEventListener("change", render));
  render();
}
