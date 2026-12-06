/* Velvora website analytics: counts visits and clicks. Respects Global Privacy Control / Do Not Track,
   asks for consent first where the law requires it (EEA, UK, Switzerland). */
(function () {
  var API = 'https://velvora-ai.velvora-alien.workers.dev';
  var K = 'vl_consent', VK = 'vl_vid';
  var opt = document.getElementById('analytics-settings');
  if (opt) opt.onclick = function (e) { e.preventDefault(); try { localStorage.removeItem(K); } catch (x) {} location.reload(); };
  if (navigator.globalPrivacyControl === true || navigator.doNotTrack === '1' || window.doNotTrack === '1') return;
  var vid, sid, started = false, t0 = Date.now(), maxScroll = 0, ended = false;

  function rid() { var a = new Uint8Array(8); crypto.getRandomValues(a); return Array.prototype.map.call(a, function (x) { return ('0' + x.toString(16)).slice(-2); }).join(''); }
  function store(s, k) { try { var v = s.getItem(k); if (!v) { v = rid(); s.setItem(k, v); } return v; } catch (e) { return rid(); } }
  function send(o) {
    o.vid = vid; o.sid = sid; o.path = location.pathname;
    o.lang = (navigator.language || '').slice(0, 12);
    try { o.tz = Intl.DateTimeFormat().resolvedOptions().timeZone; } catch (e) {}
    o.sw = screen.width; o.sh = screen.height;
    var s = JSON.stringify(o);
    try {
      if (!(navigator.sendBeacon && navigator.sendBeacon(API + '/track', new Blob([s], { type: 'text/plain' }))))
        fetch(API + '/track', { method: 'POST', body: s, keepalive: true, mode: 'no-cors' });
    } catch (e) {}
  }
  function nameOf(el) {
    if (el.id === 'dlbtn') return 'download';
    if (el.id === 'again') return 'download_retry';
    if (el.id === 'gh') return 'github_release';
    if (el.id === 'copy') return 'copy_hash';
    if (el.tagName === 'SUMMARY') return 'faq:' + (el.textContent || '').trim().slice(0, 40);
    if (el.dataset && el.dataset.t) return el.dataset.t;
    var h = (el.getAttribute && el.getAttribute('href')) || '';
    if (h.indexOf('mailto:') === 0) return 'contact';
    if (h.charAt(0) === '#' && h.length > 1) return 'nav:' + h;
    if (/^https?:/.test(h)) { try { var u = new URL(h); if (u.hostname !== location.hostname) return 'out:' + u.hostname; } catch (e) {} }
    if (/^\/(privacy|terms)/.test(h)) return 'page:' + h;
    return '';
  }
  function end() {
    if (ended || !started) return; ended = true;
    var b = maxScroll >= 95 ? 100 : maxScroll >= 70 ? 75 : maxScroll >= 45 ? 50 : maxScroll >= 20 ? 25 : 0;
    send({ type: 'end', name: String(b), val: Math.min(Math.round((Date.now() - t0) / 1000), 3600) });
  }
  function start() {
    if (started) return; started = true;
    vid = store(localStorage, VK); sid = store(sessionStorage, 'vl_sid');
    var ref = ''; try { ref = document.referrer ? new URL(document.referrer).hostname : ''; } catch (e) {}
    if (ref === location.hostname) ref = '';
    var q = new URLSearchParams(location.search);
    var utm = [q.get('utm_source'), q.get('utm_medium'), q.get('utm_campaign')].filter(Boolean).join('/') || q.get('ref') || '';
    send({ type: 'view', ref: ref || 'direct', utm: utm });
    document.addEventListener('click', function (e) {
      var el = e.target.closest && e.target.closest('button,a,summary,[data-t]');
      if (!el) return; var n = nameOf(el); if (n) send({ type: 'click', name: n });
    }, true);
    var age = document.getElementById('age');
    if (age) age.addEventListener('change', function () { if (age.checked) send({ type: 'click', name: 'age_check' }); });
    if ('IntersectionObserver' in window) {
      var seen = {};
      var io = new IntersectionObserver(function (es) { es.forEach(function (en) { if (en.isIntersecting && !seen[en.target.id]) { seen[en.target.id] = 1; send({ type: 'section', name: en.target.id }); } }); }, { threshold: 0.4 });
      ['download', 'install', 'safety', 'shots', 'faq'].forEach(function (id) { var s = document.getElementById(id); if (s) io.observe(s); });
    }
    addEventListener('scroll', function () {
      var h = document.documentElement; var p = (h.scrollTop + innerHeight) / Math.max(1, h.scrollHeight) * 100;
      if (p > maxScroll) maxScroll = p;
    }, { passive: true });
    document.addEventListener('visibilitychange', function () { if (document.visibilityState === 'hidden') end(); });
    addEventListener('pagehide', end);
  }
  function banner() {
    var d = document.createElement('div');
    d.style.cssText = 'position:fixed;left:12px;right:12px;bottom:12px;z-index:99;background:#121038;border:1px solid #3a3290;border-radius:14px;padding:14px 16px;color:#e6dfff;font:14px/1.45 system-ui,sans-serif;max-width:560px;margin:auto;box-shadow:0 10px 40px rgba(0,0,0,.5)';
    d.innerHTML = '<b>We count visits</b><br>With your OK, we log page views and clicks (for example on the Download button) together with your IP address and browser, to improve this site. <a href="/privacy" style="color:#9ad7ff">Details</a>' +
      '<div style="margin-top:10px;display:flex;gap:8px"><button id="vly" style="background:#ff3fa4;border:0;color:#fff;font-weight:700;border-radius:999px;padding:8px 18px;cursor:pointer">Accept</button>' +
      '<button id="vln" style="background:transparent;border:1px solid #3a3290;color:#b8a8ff;border-radius:999px;padding:8px 18px;cursor:pointer">Decline</button></div>';
    document.body.appendChild(d);
    d.querySelector('#vly').onclick = function () { try { localStorage.setItem(K, 'yes'); } catch (e) {} d.remove(); start(); };
    d.querySelector('#vln').onclick = function () { try { localStorage.setItem(K, 'no'); } catch (e) {} d.remove(); };
  }
  var c = null; try { c = localStorage.getItem(K); } catch (e) {}
  if (c === 'no') return;
  if (c === 'yes') return start();
  fetch(API + '/geo').then(function (r) { return r.json(); }).then(function (j) { if (j.consent) banner(); else start(); }).catch(function () { banner(); });
})();
