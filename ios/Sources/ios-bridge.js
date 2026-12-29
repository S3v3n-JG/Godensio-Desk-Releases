/* Godensio Song Mastering for iPhone and iPad: saves exports to the Files app, prints through iOS,
   and gives the access-token screen this device's own code. Runs before the desk's own scripts. */
(() => {
  if (window.GODENSIO_IOS) return; window.GODENSIO_IOS = true;
  const H = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.gd;
  if (!H) return;
  const call = (op, o) => H.postMessage(Object.assign({ op }, o || {}));
  const DEVICE = '__GD_DEVICE__';

  // the access-token screen reads this device's code from here (same as the Android app)
  window.MasteringDeskApp = { deviceCode: () => DEVICE };
  window.GodensioIOS = { device: DEVICE, call };

  const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  const busy = new Set();
  const card = () => {
    let c = document.getElementById('gdSaveCard');
    if (!c) {
      c = document.createElement('div'); c.id = 'gdSaveCard'; c.setAttribute('role', 'status');
      c.style.cssText = 'position:fixed;left:50%;bottom:calc(24px + env(safe-area-inset-bottom));transform:translateX(-50%);z-index:2147483646;background:rgba(20,16,36,.96);color:#fff;border:1px solid rgba(255,255,255,.18);border-radius:14px;padding:12px 16px;min-width:260px;max-width:90vw;font:500 14px/1.4 -apple-system,system-ui,sans-serif;box-shadow:0 10px 30px rgba(0,0,0,.45)';
      c.innerHTML = '<div style="display:flex;gap:12px;align-items:center"><div data-t style="flex:1"></div><button data-s type="button" style="display:none;appearance:none;border:0;border-radius:10px;padding:7px 12px;font:600 13px -apple-system,system-ui,sans-serif;color:#fff;background:linear-gradient(135deg,#2de2ff,#ff3ea5)">Share</button></div><div style="height:4px;border-radius:3px;background:rgba(255,255,255,.15);margin-top:8px;overflow:hidden"><i data-b style="display:block;height:100%;width:0;background:linear-gradient(90deg,#2de2ff,#ff3ea5);transition:width .2s"></i></div>';
      document.body.append(c);
    }
    return c;
  };
  const show = (t, p, done, shareName) => {
    const c = card(); c.querySelector('[data-t]').textContent = t; c.querySelector('[data-b]').style.width = Math.round((p || 0) * 100) + '%';
    const s = c.querySelector('[data-s]'); s.style.display = shareName ? '' : 'none'; s.onclick = shareName ? () => call('share', { name: shareName }) : null;
    clearTimeout(c._t); if (done) c._t = setTimeout(() => c.remove(), done);
  };
  const tick = () => new Promise(r => setTimeout(r, 0));

  async function save(href, name) {
    name = String(name || 'Godensio file').split('/').pop();
    if (busy.has(name)) { show('Still saving ' + name + '…'); return; } busy.add(name);
    try {
      show('Preparing ' + name + '…', 0);
      const blob = await (await fetch(href)).blob(), mb = blob.size / 1048576;
      const id = await call('begin', { name, type: blob.type || 'application/octet-stream' });
      if (!id) throw new Error('iOS did not allow saving');
      const CH = 1 << 20;
      for (let o = 0; o < blob.size; o += CH) {
        if (!await call('chunk', { id, data: b64(new Uint8Array(await blob.slice(o, o + CH).arrayBuffer())) })) throw new Error('write');
        if (mb > 3) { show(`Saving ${name}… ${Math.min(100, Math.round((o + CH) / blob.size * 100))}% of ${mb.toFixed(0)} MB`, (o + CH) / blob.size); await tick(); }
      }
      const saved = await call('end', { id });
      show('Saved in Files › On My iPhone › Godensio Song Mastering: ' + saved, 1, 9000, saved);
      window.dispatchEvent(new CustomEvent('gd-ios-saved', { detail: { name: saved, size: blob.size } }));
    } catch (e) {
      call('fail', { message: String(e && e.message || e) });
      show('Could not save ' + name + '. ' + (e && e.message === 'write' ? 'The device may be out of space.' : (e && e.message || '')), 0, 8000);
    } finally { busy.delete(name); }
  }
  window.GodensioIOS.save = save;

  // every download the desk makes (a link with "download" pointing at its own data) goes to the Files app instead
  const want = a => a && a.tagName === 'A' && a.hasAttribute('download') && /^(blob:|data:)/.test(a.href);
  const oc = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () { if (want(this)) { save(this.href, this.getAttribute('download')); return; } return oc.call(this); };
  const od = EventTarget.prototype.dispatchEvent;
  EventTarget.prototype.dispatchEvent = function (ev) { if (ev && ev.type === 'click' && want(this)) { save(this.href, this.getAttribute('download')); return false; } return od.call(this, ev); };
  document.addEventListener('click', e => { const a = e.target.closest && e.target.closest('a'); if (want(a) && !e.defaultPrevented) { e.preventDefault(); save(a.href, a.getAttribute('download')); } }, true);

  window.print = () => call('print', { title: document.title || 'Godensio Song Mastering' });
})();
