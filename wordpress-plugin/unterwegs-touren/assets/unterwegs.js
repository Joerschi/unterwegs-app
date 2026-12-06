(function () {
  function init() {
    if (typeof L === 'undefined') return;
    document.querySelectorAll('script.unterwegs-data').forEach(function (el) {
      var data;
      try { data = JSON.parse(el.textContent); } catch (e) { return; }
      var box = document.getElementById(el.getAttribute('data-map'));
      if (!box || !data.track || data.track.length < 2) return;

      var swisstopo = L.tileLayer(
        'https://wmts.geo.admin.ch/1.0.0/ch.swisstopo.pixelkarte-farbe/default/current/3857/{z}/{x}/{y}.jpeg',
        { maxZoom: 19, maxNativeZoom: 18, attribution: '&copy; <a href="https://www.swisstopo.admin.ch/">swisstopo</a>' }
      );
      var luftbild = L.tileLayer(
        'https://wmts.geo.admin.ch/1.0.0/ch.swisstopo.swissimage/default/current/3857/{z}/{x}/{y}.jpeg',
        { maxZoom: 19, attribution: '&copy; <a href="https://www.swisstopo.admin.ch/">swisstopo</a>' }
      );
      var osm = L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
        maxZoom: 19, attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
      });

      var map = L.map(box, { layers: [swisstopo], scrollWheelZoom: false });
      L.control.layers({ 'Landeskarte': swisstopo, 'Luftbild': luftbild, 'OpenStreetMap': osm }).addTo(map);

      var line = L.polyline(data.track, { color: '#FF6138', weight: 4, opacity: 0.9 }).addTo(map);
      var dot = function (color) {
        return { radius: 7, color: '#fff', weight: 3, fillColor: color, fillOpacity: 1 };
      };
      L.circleMarker(data.track[0], dot('#FD7906')).addTo(map).bindTooltip('Start');
      L.circleMarker(data.track[data.track.length - 1], dot('#0F1012')).addTo(map).bindTooltip('Ziel');

      (data.photos || []).forEach(function (p) {
        if (!p.thumb) return;
        var icon = L.divIcon({
          className: 'unterwegs-photo-icon',
          html: '<img src="' + encodeURI(p.thumb) + '" alt="">',
          iconSize: [40, 40], iconAnchor: [20, 20]
        });
        var popup = document.createElement('div');
        popup.className = 'unterwegs-popup';
        var a = document.createElement('a');
        a.href = p.full || p.thumb; a.target = '_blank'; a.rel = 'noopener';
        var img = document.createElement('img');
        img.src = p.thumb; img.alt = p.caption || '';
        a.appendChild(img); popup.appendChild(a);
        if (p.caption) {
          var c = document.createElement('div');
          c.textContent = p.caption; popup.appendChild(c);
        }
        L.marker([p.lat, p.lon], { icon: icon }).addTo(map).bindPopup(popup, { maxWidth: 260 });
      });

      map.fitBounds(line.getBounds(), { padding: [20, 20] });
      (window.__uwMaps = window.__uwMaps || []).push(map);
      map.on('click', function () { map.scrollWheelZoom.enable(); });
    });
  }
  // „Auf der Karte zeigen“ aus der Galerie
  document.addEventListener('uw:showOnMap', function (e) {
    var m = (window.__uwMaps || [])[0];
    if (!m || !e.detail || isNaN(e.detail.lat)) return;
    var box = m.getContainer();
    box.scrollIntoView({ behavior: 'smooth', block: 'center' });
    setTimeout(function () {
      m.flyTo([e.detail.lat, e.detail.lon], 16, { duration: 1.2 });
      var html = '<div class="unterwegs-popup">' + (e.detail.img ? '<img src="' + encodeURI(e.detail.img) + '" alt="">' : '') +
        (e.detail.caption ? '<div></div>' : '') + '</div>';
      var pop = L.popup({ maxWidth: 260 }).setLatLng([e.detail.lat, e.detail.lon]).setContent(html);
      setTimeout(function () {
        pop.openOn(m);
        var d = pop.getElement() && pop.getElement().querySelector('.unterwegs-popup div');
        if (d) d.textContent = e.detail.caption;
      }, 1300);
    }, 400);
  });

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
