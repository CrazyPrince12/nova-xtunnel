// NOVA XTUNNEL - shared panel behaviors (loaded on every page via partials/head.ejs)

(function () {
  const EYE_OPEN = '<svg width="16" height="16" viewBox="0 0 16 16" fill="none"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5Z" stroke="currentColor" stroke-width="1.4"/><circle cx="8" cy="8" r="2.1" stroke="currentColor" stroke-width="1.4"/></svg>';
  const EYE_OFF = '<svg width="16" height="16" viewBox="0 0 16 16" fill="none"><path d="M1 8s2.5-5 7-5c1.4 0 2.6.4 3.6 1M15 8s-2.5 5-7 5c-1.4 0-2.6-.4-3.6-1" stroke="currentColor" stroke-width="1.4"/><path d="M1.5 1.5l13 13" stroke="currentColor" stroke-width="1.4"/></svg>';

  function attachPasswordToggles() {
    document.querySelectorAll('input[type="password"]').forEach((input) => {
      if (input.dataset.toggleAttached) return;
      input.dataset.toggleAttached = '1';

      const wrapper = document.createElement('div');
      wrapper.className = 'password-field';
      input.parentNode.insertBefore(wrapper, input);
      wrapper.appendChild(input);

      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'password-toggle';
      btn.setAttribute('aria-label', 'Afficher le mot de passe');
      btn.tabIndex = -1;
      btn.innerHTML = EYE_OPEN;
      wrapper.appendChild(btn);

      btn.addEventListener('click', () => {
        const willShow = input.type === 'password';
        input.type = willShow ? 'text' : 'password';
        btn.innerHTML = willShow ? EYE_OFF : EYE_OPEN;
        btn.setAttribute('aria-label', willShow ? 'Masquer le mot de passe' : 'Afficher le mot de passe');
      });
    });
  }

  function attachActionMenus() {
    document.querySelectorAll('[data-menu-toggle]').forEach((btn) => {
      if (btn.dataset.menuAttached) return;
      btn.dataset.menuAttached = '1';
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const menu = btn.closest('.action-menu');
        const wasOpen = menu.classList.contains('open');
        document.querySelectorAll('.action-menu.open').forEach((m) => m.classList.remove('open'));
        if (!wasOpen) menu.classList.add('open');
      });
    });
    document.addEventListener('click', () => {
      document.querySelectorAll('.action-menu.open').forEach((m) => m.classList.remove('open'));
    });
  }

  function showCopyToast(message) {
    let toast = document.querySelector('.copy-toast');
    if (!toast) {
      toast = document.createElement('div');
      toast.className = 'copy-toast';
      document.body.appendChild(toast);
    }
    toast.textContent = message;
    toast.classList.add('show');
    clearTimeout(toast._hideTimer);
    toast._hideTimer = setTimeout(() => toast.classList.remove('show'), 1800);
  }

  function attachCopyButtons() {
    document.querySelectorAll('[data-copy-target]').forEach((btn) => {
      if (btn.dataset.copyAttached) return;
      btn.dataset.copyAttached = '1';
      btn.addEventListener('click', () => {
        const source = document.getElementById(btn.dataset.copyTarget);
        if (!source) return;
        const text = source.textContent.trim();
        const done = () => {
          showCopyToast(btn.dataset.copiedLabel || 'Copié !');
          document.querySelectorAll('.action-menu.open').forEach((m) => m.classList.remove('open'));
        };
        if (navigator.clipboard && window.isSecureContext) {
          navigator.clipboard.writeText(text).then(done).catch(done);
        } else {
          const ta = document.createElement('textarea');
          ta.value = text;
          ta.style.position = 'fixed';
          ta.style.opacity = '0';
          document.body.appendChild(ta);
          ta.select();
          try { document.execCommand('copy'); } catch { /* best effort */ }
          document.body.removeChild(ta);
          done();
        }
      });
    });
  }

  // Real-time counters on the reseller dashboard / admin reseller detail page. The page's
  // container carries data-live-stats="<json url>"; elements to refresh are tagged with
  // data-live / data-live-bar / data-live-client-* attributes (see the EJS views). The
  // server-side limiter updates per-client usage every 30 s, so polling every 15 s is enough.
  const LIVE_STATS_INTERVAL_MS = 15000;

  function setText(selector, value) {
    if (value == null) return;
    const text = String(value);
    document.querySelectorAll(selector).forEach((el) => {
      if (el.textContent !== text) el.textContent = text;
    });
  }

  function setBar(el, pct, level) {
    if (!el || pct == null) return;
    el.style.width = pct + '%';
    if (level !== undefined) {
      el.classList.remove('quota-bar-warning', 'quota-bar-danger');
      if (level) el.classList.add(level);
    }
  }

  function applyLiveStats(data) {
    ['online', 'consumed', 'lockedClients', 'expiredClients'].forEach((key) => {
      setText('[data-live="' + key + '"]', data[key]);
    });
    if (data.consumedPct != null) {
      document.querySelectorAll('[data-live-bar="consumed"]').forEach((el) => setBar(el, data.consumedPct));
    }
    (data.clients || []).forEach((c) => {
      if (c.online != null) setText('[data-live-client-online="' + c.id + '"]', c.online);
      if (c.used != null) setText('[data-live-client-used="' + c.id + '"]', c.used);
      if (c.pct != null) {
        setBar(document.querySelector('[data-live-client-bar="' + c.id + '"]'), c.pct, c.level);
        const pctEl = document.querySelector('[data-live-client-pct="' + c.id + '"]');
        if (pctEl) {
          pctEl.textContent = c.pct + '%';
          pctEl.classList.remove('quota-bar-warning', 'quota-bar-danger');
          if (c.level) pctEl.classList.add(c.level);
        }
      }
    });
  }

  function initLiveStats() {
    const root = document.querySelector('[data-live-stats]');
    if (!root || root.dataset.liveAttached) return;
    root.dataset.liveAttached = '1';
    const url = root.dataset.liveStats;
    let inFlight = false;

    function poll() {
      if (document.hidden || inFlight) return;
      inFlight = true;
      fetch(url, { credentials: 'same-origin', headers: { Accept: 'application/json' }, cache: 'no-store' })
        .then((r) => {
          const type = r.headers.get('content-type') || '';
          // A logged-out session gets redirected to the HTML login page: ignore it silently.
          if (!r.ok || type.indexOf('application/json') === -1) return null;
          return r.json();
        })
        .then((data) => { if (data) applyLiveStats(data); })
        .catch(() => { /* network hiccup: try again on the next tick */ })
        .then(() => { inFlight = false; });
    }

    setInterval(poll, LIVE_STATS_INTERVAL_MS);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) poll(); });
  }

  function initAll() {
    attachPasswordToggles();
    attachActionMenus();
    attachCopyButtons();
    initLiveStats();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initAll);
  } else {
    initAll();
  }
})();
