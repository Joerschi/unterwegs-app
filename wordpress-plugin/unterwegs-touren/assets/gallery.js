/* Unterwegs – eigene Bildergalerie mit Lightbox.
   Fängt den Klick ab, bevor andere Lightboxen (Theme/Elementor) reagieren,
   damit die Galerie nur einmal aufgeht. */
(function () {
  var box, img, cap, count, items = [], idx = 0, startX = null;

  function build() {
    box = document.createElement('div');
    box.className = 'uw-lb';
    box.innerHTML =
      '<button class="uw-lb__close" aria-label="Schliessen">×</button>' +
      '<button class="uw-lb__prev" aria-label="Zurück">‹</button>' +
      '<figure class="uw-lb__fig"><img alt=""><figcaption></figcaption></figure>' +
      '<button class="uw-lb__next" aria-label="Weiter">›</button>' +
      '<div class="uw-lb__count"></div>';
    document.body.appendChild(box);
    img = box.querySelector('img');
    cap = box.querySelector('figcaption');
    count = box.querySelector('.uw-lb__count');
    box.querySelector('.uw-lb__close').addEventListener('click', close);
    box.querySelector('.uw-lb__prev').addEventListener('click', function (e) { e.stopPropagation(); show(idx - 1); });
    box.querySelector('.uw-lb__next').addEventListener('click', function (e) { e.stopPropagation(); show(idx + 1); });
    box.addEventListener('click', function (e) { if (e.target === box || e.target.classList.contains('uw-lb__fig')) close(); });
    box.addEventListener('touchstart', function (e) { startX = e.touches[0].clientX; }, { passive: true });
    box.addEventListener('touchend', function (e) {
      if (startX === null) return;
      var dx = e.changedTouches[0].clientX - startX;
      if (Math.abs(dx) > 50) show(idx + (dx < 0 ? 1 : -1));
      startX = null;
    });
  }

  function show(i) {
    if (!items.length) return;
    idx = (i + items.length) % items.length;
    var a = items[idx];
    img.src = a.getAttribute('href');
    img.alt = a.dataset.caption || '';
    cap.textContent = a.dataset.caption || '';
    count.textContent = (idx + 1) + ' / ' + items.length;
    box.classList.toggle('uw-lb--single', items.length < 2);
    var next = items[(idx + 1) % items.length];
    if (next) { var pre = new Image(); pre.src = next.getAttribute('href'); }
  }

  function open(list, i) {
    if (!box) build();
    items = list;
    show(i);
    box.classList.add('is-open');
    document.documentElement.classList.add('uw-lb-lock');
  }

  function close() {
    box.classList.remove('is-open');
    document.documentElement.classList.remove('uw-lb-lock');
    img.src = '';
  }

  // Capture-Phase: läuft vor den Klick-Handlern anderer Lightboxen
  window.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('[data-uw-gallery] .uw-gallery__item');
    if (!a) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    var list = [].slice.call(a.closest('[data-uw-gallery]').querySelectorAll('.uw-gallery__item'));
    open(list, list.indexOf(a));
  }, true);

  document.addEventListener('keydown', function (e) {
    if (!box || !box.classList.contains('is-open')) return;
    if (e.key === 'Escape') close();
    if (e.key === 'ArrowRight') show(idx + 1);
    if (e.key === 'ArrowLeft') show(idx - 1);
  });
})();
