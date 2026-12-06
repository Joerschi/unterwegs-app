/* Unterwegs – trägt alle Touren aus der App in die Startseiten-Karte ein.
   Aufruf aus dem Karten-Widget:  if(window.UnterwegsMap) UnterwegsMap.add(map, layers, COLORS, pop); */
(function () {
  window.UnterwegsMap = {
    add: function (map, layers, colors, pop) {
      if (!window.L || !map || !window.UnterwegsMapUrl) return;
      fetch(window.UnterwegsMapUrl)
        .then(function (r) { return r.json(); })
        .then(function (tours) {
          (tours || []).forEach(function (t) {
            if (!t.pts || t.pts.length < 2) return;
            var type = layers[t.t] ? t.t : 'hike';
            var line = L.polyline(t.pts, { color: (colors && colors[type]) || '#FF6138', weight: 4, opacity: 0.9 })
              .bindPopup(pop ? pop({ n: t.n, y: t.y, l: t.l }) : t.n)
              .addTo(map);
            line.on('mouseover', function () { line.setStyle({ weight: 7 }); })
                .on('mouseout', function () { line.setStyle({ weight: 4 }); });
            if (layers[type]) layers[type].push(line);
          });
        })
        .catch(function () {});
    }
  };
})();
