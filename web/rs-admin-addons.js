/* RS AdminMenu v0.15.15 — Non-Invasive Ctrl+K Quick Ops+ Palette & Lag Hunter */
(() => {
  'use strict';
  const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rs-adminmenu';

  function nuiPost(name, body) {
    return fetch(`https://${RES}/${name}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(body || {})
    }).then((r) => r.json()).catch(() => ({ ok: false }));
  }

  function rpcCall(action, data) {
    return nuiPost('rpc', { name: action, data: data || {} });
  }

  function isAdminVisible() {
    const app = document.getElementById('app') || document.querySelector('.tablet-shell,.admin-shell,main');
    if (!app) return false;
    const cs = getComputedStyle(app);
    return cs.display !== 'none' && cs.visibility !== 'hidden' && !app.hidden && !app.classList.contains('hidden');
  }

  const ACTIONS = [
    { id: 'rescue_self', title: 'Hard Rescue Self (Unstick + Reset Focus)', desc: 'Detaches, unfreezes, restores collision, and clears local stuck props on yourself.', tag: 'RESCUE', run: () => rpcCall('addon:rescuePlayer', { resetBucket: false }) },
    { id: 'rescue_bucket', title: 'Hard Rescue Self + Routing Bucket 0', desc: 'Full unstick plus resets your routing bucket back to main dimension (0).', tag: 'BUCKET 0', run: () => rpcCall('addon:rescuePlayer', { resetBucket: true }) },
    { id: 'lag_hunter', title: 'Refresh Lag Hunter Pool Snapshot (150m)', desc: 'Samples nearby CPed, CVehicle, CObject, and orphaned local attached prop counts.', tag: 'PROFILER', run: () => refreshStats() },
    { id: 'sweep_orphans', title: 'Sweep Orphan Local Props (120m)', desc: 'Server-audited cleanup of un-networked orphaned local objects within 120m.', tag: 'CLEANUP', run: () => rpcCall('addon:sweepOrphans', { radius: 120 }) },
    { id: 'save_spot', title: 'Save Return Breadcrumb Here', desc: 'Pushes your current coordinates onto the /rsback return stack.', tag: 'NAV', run: () => nuiPost('addonSaveSpot', { label: 'Ops+ spot' }) },
    { id: 'return_spot', title: 'Return to Last Saved Breadcrumb (/rsback)', desc: 'Teleports back to the most recent saved admin spot.', tag: 'NAV', run: () => nuiPost('addonReturnSpot', {}) },
  ];

  let fab, backdrop, searchInput, listEl, statsEl, statusEl;

  function setStatus(msg) {
    if (statusEl) statusEl.textContent = msg || '';
  }

  async function refreshStats() {
    const res = await nuiPost('addonLagHunter', { radius: 150 });
    const d = res && res.data;
    if (!d || !statsEl) return res;
    statsEl.innerHTML =
      `<div class="rs-ops-stat"><span>Peds (150m)</span><b>${d.peds.near} / ${d.peds.total}</b></div>` +
      `<div class="rs-ops-stat"><span>Vehicles</span><b>${d.vehicles.near} / ${d.vehicles.total}</b></div>` +
      `<div class="rs-ops-stat"><span>Objects</span><b>${d.objects.near} / ${d.objects.total}</b></div>` +
      `<div class="rs-ops-stat"><span>Orphans</span><b>${d.objects.orphans}</b></div>`;
    return res;
  }

  function renderList(filter) {
    if (!listEl) return;
    const q = String(filter || '').trim().toLowerCase();
    const rows = ACTIONS.filter((a) => !q || a.title.toLowerCase().includes(q) || a.desc.toLowerCase().includes(q) || a.tag.toLowerCase().includes(q));
    listEl.innerHTML = rows.map((a) =>
      `<button type="button" class="rs-ops-item" data-ops-id="${a.id}"><div><strong>${a.title}</strong><small>${a.desc}</small></div><span class="rs-ops-badge">${a.tag}</span></button>`
    ).join('') || '<div class="rs-ops-status">No matching Ops+ commands.</div>';
    listEl.querySelectorAll('[data-ops-id]').forEach((btn) => {
      btn.onclick = async () => {
        const act = ACTIONS.find((x) => x.id === btn.dataset.opsId);
        if (!act) return;
        setStatus(`Running ${act.title}...`);
        const res = await act.run();
        if (res && res.ok === false) setStatus(res.error || 'Action denied or unavailable.');
        else setStatus(`Done: ${act.title}`);
        void refreshStats();
      };
    });
  }

  function openPalette() {
    if (!backdrop) return;
    backdrop.hidden = false;
    searchInput.value = '';
    setStatus('');
    renderList('');
    void refreshStats();
    setTimeout(() => searchInput.focus(), 0);
  }

  function closePalette() {
    if (backdrop) backdrop.hidden = true;
  }

  function mount() {
    if (document.getElementById('rsOpsBackdrop')) return;
    fab = document.createElement('button');
    fab.type = 'button';
    fab.id = 'rsOpsFab';
    fab.className = 'rs-ops-fab';
    fab.innerHTML = '<span>OPS+</span><kbd>Ctrl+K</kbd>';
    fab.hidden = true;
    fab.onclick = openPalette;

    backdrop = document.createElement('div');
    backdrop.id = 'rsOpsBackdrop';
    backdrop.className = 'rs-ops-backdrop';
    backdrop.hidden = true;
    backdrop.innerHTML =
      '<div class="rs-ops-modal" role="dialog" aria-label="RS Admin Ops+ Palette">' +
      '<div class="rs-ops-head"><input id="rsOpsSearch" class="rs-ops-search" type="text" placeholder="Search Ops+ rescue, profiler, cleanup, navigation..."><button id="rsOpsClose" type="button" class="rs-ops-close">ESC</button></div>' +
      '<div class="rs-ops-body"><div id="rsOpsStats" class="rs-ops-stats"></div><div id="rsOpsList" class="rs-ops-list"></div><div id="rsOpsStatus" class="rs-ops-status"></div></div>' +
      '</div>';

    document.body.appendChild(fab);
    document.body.appendChild(backdrop);

    searchInput = document.getElementById('rsOpsSearch');
    listEl = document.getElementById('rsOpsList');
    statsEl = document.getElementById('rsOpsStats');
    statusEl = document.getElementById('rsOpsStatus');

    document.getElementById('rsOpsClose').onclick = closePalette;
    backdrop.addEventListener('click', (e) => { if (e.target === backdrop) closePalette(); });
    searchInput.addEventListener('input', () => renderList(searchInput.value));

    document.addEventListener('keydown', (e) => {
      if ((e.ctrlKey || e.metaKey) && String(e.key).toLowerCase() === 'k') {
        if (!isAdminVisible()) return;
        e.preventDefault();
        if (backdrop.hidden) openPalette(); else closePalette();
      } else if (e.key === 'Escape' && !backdrop.hidden) {
        e.preventDefault();
        closePalette();
      }
    });

    // Keep FAB synced with tablet visibility and auto-close palette on NUI close
    window.addEventListener('message', (e) => {
      const m = e && e.data;
      if (!m || typeof m !== 'object') return;
      if (m.action === 'close' || m.type === 'close' || m.open === false) {
        closePalette();
        fab.hidden = true;
      } else if (m.action === 'open' || m.type === 'open' || m.open === true) {
        fab.hidden = false;
      }
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', mount);
  else mount();
})();

/* RS AdminMenu v0.15.19 — Object Catalog Live Thumbnails via cdn.gtahash.com */
(() => {
  'use strict';
  const baseEntityArtwork = typeof window.entityArtwork === 'function' ? window.entityArtwork : null;
  if (!baseEntityArtwork) return;

  const escAttr = (s) => String(s == null ? '' : s)
    .replace(/&/g, '&amp;')
    .replace(/"/g, '&quot;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');

  const OBJECT_CUBE_SVG =
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" aria-hidden="true">' +
    '<path d="m12 2 9 5v10l-9 5-9-5V7Zm0 10v10M3 7l9 5 9-5"/>' +
    '</svg>';

  window.entityArtwork = function entityArtworkWithObjects(row, kind, fallback) {
    if (kind !== 'ped' && row && row.model) {
      const model = String(row.model).trim().toLowerCase();
      if (model) {
        const enc = encodeURIComponent(model);
        const thumbUrl = `https://cdn.gtahash.com/objects/thumbs/${enc}.webp`;
        const fullUrl = `https://cdn.gtahash.com/objects/${enc}.webp`;
        const alt = escAttr(row.label || row.model);
        return (
          `<div class="native-photo" data-rs-obj-model="${escAttr(model)}">` +
          `<img src="${thumbUrl}" data-rs-obj-fallback="${fullUrl}" alt="${alt}" loading="lazy" decoding="async" referrerpolicy="no-referrer">` +
          `</div>`
        );
      }
    }
    return baseEntityArtwork(row, kind, fallback);
  };

  document.addEventListener('error', (e) => {
    const img = e.target;
    if (!img || img.tagName !== 'IMG') return;
    const wrap = img.closest('.native-photo[data-rs-obj-model]');
    if (!wrap) return;

    const nextUrl = img.getAttribute('data-rs-obj-fallback');
    if (nextUrl) {
      img.removeAttribute('data-rs-obj-fallback');
      img.src = nextUrl;
      return;
    }

    wrap.classList.add('native-photo-empty');
    wrap.innerHTML = `<span class="native-glyph">${OBJECT_CUBE_SVG}</span><small>3D PREVIEW AVAILABLE</small>`;
  }, true);
})();
