/* Unterwegs – Galerie: Bento-Raster, Einblenden beim Scrollen,
   Lightbox mit Unschärfe-Hintergrund, Filmstreifen, Diashow im Story-Stil
   und „Auf der Karte zeigen“. Fängt den Klick vor anderen Lightboxen ab. */
(function () {
  var DURATION = 5000;
  var lb, stage, cap, count, strip, bars, mapBtn, playBtn;
  var items = [], idx = 0, timer = null, playing = false, t0 = 0, raf = null;
  var touch = null;

  // Vorschaubild-URL: data-thumb (Lazy-Load-Plugins wie Smush ersetzen img.src durch Platzhalter)
  function thumbOf(a) {
    var img = a.querySelector('img');
    return a.dataset.thumb || (img && (img.dataset.src || img.dataset.lazySrc || img.currentSrc || img.src)) || a.getAttribute('href');
  }

  function el(tag, cls, html) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html) e.innerHTML = html;
    return e;
  }

  function build() {
    lb = el('div', 'uw-lb');
    lb.innerHTML =
      '<div class="uw-lb__bg"></div>' +
      '<div class="uw-lb__bars"></div>' +
      '<div class="uw-lb__top"><span class="uw-lb__count"></span>' +
      '<div class="uw-lb__tools">' +
      '<button class="uw-lb__btn uw-lb__playbtn" aria-label="Diashow">▶</button>' +
      '<button class="uw-lb__btn uw-lb__close" aria-label="Schliessen">✕</button></div></div>' +
      '<button class="uw-lb__nav uw-lb__prev" aria-label="Zurück">‹</button>' +
      '<div class="uw-lb__stage"></div>' +
      '<button class="uw-lb__nav uw-lb__next" aria-label="Weiter">›</button>' +
      '<div class="uw-lb__bottom"><p class="uw-lb__cap"></p>' +
      '<button class="uw-lb__map">📍 Auf der Karte zeigen</button>' +
      '<div class="uw-lb__strip"></div></div>';
    document.body.appendChild(lb);
    stage = lb.querySelector('.uw-lb__stage');
    cap = lb.querySelector('.uw-lb__cap');
    count = lb.querySelector('.uw-lb__count');
    strip = lb.querySelector('.uw-lb__strip');
    bars = lb.querySelector('.uw-lb__bars');
    mapBtn = lb.querySelector('.uw-lb__map');
    playBtn = lb.querySelector('.uw-lb__playbtn');

    lb.querySelector('.uw-lb__close').onclick = close;
    lb.querySelector('.uw-lb__prev').onclick = function () { go(idx - 1, true); };
    lb.querySelector('.uw-lb__next').onclick = function () { go(idx + 1, true); };
    playBtn.onclick = function () { playing ? pause() : play(); };
    mapBtn.onclick = function () {
      var a = items[idx];
      close();
      document.dispatchEvent(new CustomEvent('uw:showOnMap', {
        detail: { lat: +a.dataset.lat, lon: +a.dataset.lon, caption: a.dataset.caption || '', img: thumbOf(a) }
      }));
    };
    stage.addEventListener('click', function (e) {
      // Tippen links/rechts wie bei Stories
      var r = stage.getBoundingClientRect();
      go(e.clientX < r.left + r.width / 3 ? idx - 1 : idx + 1, true);
    });
    lb.addEventListener('touchstart', function (e) {
      touch = { x: e.touches[0].clientX, y: e.touches[0].clientY };
    }, { passive: true });
    lb.addEventListener('touchend', function (e) {
      if (!touch) return;
      var dx = e.changedTouches[0].clientX - touch.x, dy = e.changedTouches[0].clientY - touch.y;
      if (dy > 90 && Math.abs(dy) > Math.abs(dx)) close();
      else if (Math.abs(dx) > 50) go(idx + (dx < 0 ? 1 : -1), true);
      touch = null;
    });
  }

  function render() {
    strip.innerHTML = '';
    bars.innerHTML = '';
    items.forEach(function (a, i) {
      var t = el('button', 'uw-lb__thumb');
      t.style.backgroundImage = 'url("' + thumbOf(a) + '")';
      t.onclick = function () { go(i, true); };
      strip.appendChild(t);
      bars.appendChild(el('span', '', '<i></i>'));
    });
  }

  function go(i, manual) {
    if (!items.length) return;
    idx = (i + items.length) % items.length;
    var a = items[idx], src = a.getAttribute('href');
    var img = el('img', 'uw-lb__img');
    img.alt = a.dataset.caption || '';
    img.onload = function () { img.classList.add('is-in'); };
    img.src = src;
    var old = stage.querySelectorAll('.uw-lb__img');
    stage.appendChild(img);
    setTimeout(function () { old.forEach(function (o) { o.remove(); }); }, 450);
    if (img.complete) img.classList.add('is-in');

    lb.querySelector('.uw-lb__bg').style.backgroundImage = 'url("' + thumbOf(a) + '")';
    cap.textContent = a.dataset.caption || '';
    count.textContent = String(idx + 1).padStart(2, '0') + ' / ' + String(items.length).padStart(2, '0');
    mapBtn.style.display = a.dataset.lat ? '' : 'none';
    [].forEach.call(strip.children, function (t, j) { t.classList.toggle('is-active', j === idx); });
    var act = strip.children[idx];
    // Nur den Filmstreifen scrollen – scrollIntoView würde auch die Lightbox selbst verschieben
    if (act) {
      strip.scrollTo({ left: act.offsetLeft - strip.clientWidth / 2 + act.offsetWidth / 2, behavior: 'smooth' });
    }
    [].forEach.call(bars.children, function (b, j) {
      b.firstChild.style.width = j < idx ? '100%' : '0%';
    });
    var next = items[(idx + 1) % items.length];
    if (next) { var pre = new Image(); pre.src = next.getAttribute('href'); }
    if (playing) { t0 = performance.now(); }
    if (manual && playing) t0 = performance.now();
  }

  function tick(now) {
    if (!playing) return;
    var p = Math.min(1, (now - t0) / DURATION);
    var bar = bars.children[idx];
    if (bar) bar.firstChild.style.width = (p * 100) + '%';
    if (p >= 1) {
      if (idx === items.length - 1) { pause(); return; }
      go(idx + 1);
    }
    raf = requestAnimationFrame(tick);
  }

  function play() {
    playing = true;
    lb.classList.add('is-playing');
    playBtn.textContent = '❚❚';
    t0 = performance.now();
    raf = requestAnimationFrame(tick);
  }

  function pause() {
    playing = false;
    lb.classList.remove('is-playing');
    playBtn.textContent = '▶';
    cancelAnimationFrame(raf);
  }

  function open(list, i, autoplay) {
    if (!lb) build();
    items = list;
    render();
    lb.classList.add('is-open');
    document.documentElement.classList.add('uw-lb-lock');
    go(i);
    if (autoplay) play(); else pause();
  }

  function close() {
    pause();
    lb.classList.remove('is-open');
    document.documentElement.classList.remove('uw-lb-lock');
  }

  // Capture-Phase: vor den Klick-Handlern anderer Lightboxen
  window.addEventListener('click', function (e) {
    var t = e.target;
    if (!t.closest) return;
    var playTrigger = t.closest('[data-uw-gallery] [data-uw-play]');
    var a = t.closest('[data-uw-gallery] .uw-gallery__item');
    if (!a && !playTrigger) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    var g = (a || playTrigger).closest('[data-uw-gallery]');
    var list = [].slice.call(g.querySelectorAll('.uw-gallery__item'));
    open(list, a ? list.indexOf(a) : 0, !!playTrigger);
  }, true);

  document.addEventListener('keydown', function (e) {
    if (!lb || !lb.classList.contains('is-open')) return;
    if (e.key === 'Escape') close();
    if (e.key === 'ArrowRight') go(idx + 1, true);
    if (e.key === 'ArrowLeft') go(idx - 1, true);
    if (e.key === ' ') { e.preventDefault(); playing ? pause() : play(); }
  });

  // Einblenden beim Scrollen
  function reveal() {
    var tiles = document.querySelectorAll('.uw-gal__item:not(.is-in)');
    if (!('IntersectionObserver' in window)) {
      tiles.forEach(function (t) { t.classList.add('is-in'); });
      return;
    }
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (en.isIntersecting) { en.target.classList.add('is-in'); io.unobserve(en.target); }
      });
    }, { rootMargin: '0px 0px -8% 0px' });
    tiles.forEach(function (t) { io.observe(t); });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', reveal);
  else reveal();
})();
