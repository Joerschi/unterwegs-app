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

/* Unterwegs – Weltkarte „Wo ich schon war“ (.wm-svg):
   neue Touren aus der App bekommen automatisch einen Punkt und eine Kachel.
   Liegt schon ein Punkt in der Nähe (< 5 km), wird nur die Kachel ergänzt. */
(function () {
  var NS = 'http://www.w3.org/2000/svg';
  var TYPES = { hike: 'Wandern', moto: 'Motorrad', trip: 'Urlaub' };
  // Projektion wie beim Bau der Karte (Hauptkarte + Alpen-Ausschnitt)
  var LON0 = -85, LON1 = 112, LAT1 = 62, KX = 1000 / (LON1 - LON0), KY = KX * 1.18;
  var A = [5.5, 14.5, 44.6, 48.6];

  function km(a, b) {
    var r = Math.PI / 180, dLat = (b[0] - a[0]) * r, dLon = (b[1] - a[1]) * r;
    var h = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(a[0] * r) * Math.cos(b[0] * r) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
    return 12742 * Math.asin(Math.sqrt(h));
  }
  function shortName(t) {
    // „Spaziergang auf der Klewenalp“ → „Klewenalp“; sonst das Ziel aus der App, sonst der Titel
    var n = String(t.n).replace(/\s*[:–].*$/, '');
    var m = n.match(/(?:auf(?:s| den| die| der| dem)?|zum|zur|nach|im|am|um den|um die|über den|über die|ins)\s+(.+)$/i);
    if (m) return m[1].trim();
    return t.z || n.trim();
  }
  function make(tag, attrs, text) {
    var e = document.createElementNS(NS, tag);
    Object.keys(attrs).forEach(function (k) { e.setAttribute(k, attrs[k]); });
    if (text) e.textContent = text;
    return e;
  }
  function pin(parent, x, y, name, title, href, left, delay) {
    var a = make('a', { href: href, 'class': 'wm-pin wm-pin--new', style: '--d:' + delay.toFixed(2) + 's' });
    a.appendChild(make('title', {}, title));
    a.appendChild(make('circle', { 'class': 'wm-pulse', cx: x.toFixed(1), cy: y.toFixed(1), r: 7 }));
    a.appendChild(make('circle', { 'class': 'wm-dot', cx: x.toFixed(1), cy: y.toFixed(1), r: 5.5 }));
    var lbl = { 'class': 'wm-label', x: (left ? x - 9 : x + 9).toFixed(1), y: (y - 8).toFixed(1) };
    if (left) lbl['text-anchor'] = 'end';
    a.appendChild(make('text', lbl, name));
    parent.appendChild(a);
  }

  function run() {
    var svg = document.querySelector('.wm-svg');
    if (!svg || !window.UnterwegsMapUrl || svg.getAttribute('data-uw-done')) return;
    svg.setAttribute('data-uw-done', '1');
    var inset = svg.querySelector('.wm-inset');
    var bg = svg.querySelector('.wm-inset-bg');
    var AX = bg ? +bg.getAttribute('x') : 16, AY = bg ? +bg.getAttribute('y') : 16;
    var AKX = (bg ? +bg.getAttribute('width') : 280) / (A[1] - A[0]), AKY = AKX * 1.45;
    var chips = document.querySelector('.wm__chips');

    // vorhandene Punkte zurückrechnen (für die Nähe-Prüfung)
    var known = [].map.call(svg.querySelectorAll('.wm-pin .wm-dot'), function (c) {
      var x = +c.getAttribute('cx'), y = +c.getAttribute('cy');
      var inIn = inset && inset.contains(c);
      return inIn ? [A[3] - (y - AY) / AKY, A[0] + (x - AX) / AKX] : [LAT1 - y / KY, LON0 + x / KX];
    });
    var knownLinks = [].map.call(document.querySelectorAll('.wm-chip'), function (a) { return a.getAttribute('href'); });

    fetch(window.UnterwegsMapUrl)
      .then(function (r) { return r.json(); })
      .then(function (tours) {
        (tours || []).slice().sort(function (a, b) { return (a.d || 0) - (b.d || 0); }).forEach(function (t, i) {
          var s = t.s || (t.pts && t.pts[0]);
          if (!s || knownLinks.indexOf(t.l) >= 0) return;
          var name = shortName(t);
          var near = known.some(function (k) { return km(k, s) < 5; });
          if (!near) {
            var inAlps = s[1] > A[0] && s[1] < A[1] && s[0] > A[2] && s[0] < A[3];
            if (inAlps && inset) {
              var ax = (s[1] - A[0]) * AKX, ay = (A[3] - s[0]) * AKY;
              pin(inset, AX + ax, AY + ay, name, name + ' · ' + (TYPES[t.t] || ''), t.l, false, 0.2 + i * 0.12);
            } else {
              var x = (s[1] - LON0) * KX, y = (LAT1 - s[0]) * KY;
              pin(svg, x, y, name, name + ' · ' + (TYPES[t.t] || ''), t.l, x > 880, 0.2 + i * 0.12);
            }
            known.push(s);
          }
          if (chips) {
            var a = document.createElement('a');
            a.className = 'wm-chip wm-chip--new';
            a.href = t.l;
            a.innerHTML = '<b></b><span></span>';
            a.firstChild.textContent = name;
            a.lastChild.textContent = (TYPES[t.t] || 'Tour') + (t.y ? ' · ' + t.y : '');
            a.title = t.n;
            chips.insertBefore(a, chips.firstChild);
          }
          knownLinks.push(t.l);
        });
      })
      .catch(function () {});
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', run); else run();
})();
