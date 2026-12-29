/* Automatic check, used only when the app is started with -selftest (on GitHub's iPhone simulator).
   Opens the desk, checks storage, the separator files and WebAssembly, the engine, then masters a short
   test song from start to finish and saves the result through the iOS bridge. */
window.__gdSelfTest = async () => {
  const R = { ok: false, steps: [] }, t0 = Date.now();
  const log = (k, v) => { R[k] = v; R.steps.push(((Date.now() - t0) / 1000).toFixed(1) + 's ' + k + ': ' + (typeof v === 'string' ? v : JSON.stringify(v))); };
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const $ = id => document.getElementById(id);
  const until = async (f, ms) => { const t = Date.now(); while (Date.now() - t < ms) { try { const v = f(); if (v) return v; } catch (e) { } await sleep(300); } return null; };
  const visible = el => !!el && el.isConnected && !el.classList.contains('hide') && getComputedStyle(el).display !== 'none' && getComputedStyle(el).visibility !== 'hidden';
  try {
    log('title', document.title);
    log('bridge', !!(window.GodensioIOS && window.MasteringDeskApp && /^[0-9A-Z]{4}-[0-9A-Z]{4}$/.test(MasteringDeskApp.deviceCode())));
    log('splashDone', !!await until(() => !visible($('splash')) || getComputedStyle($('splash')).opacity === '0', 30000));
    log('gateShown', visible($('gate')));
    log('localStorage', (() => { try { localStorage.setItem('gd-selftest', '1'); return localStorage.getItem('gd-selftest') === '1'; } catch (e) { return String(e); } })());
    log('indexedDB', await new Promise(r => { try { const q = indexedDB.open('gd-selftest', 1); q.onsuccess = () => { q.result.close(); r(true); }; q.onerror = () => r('error ' + q.error); } catch (e) { r(String(e)); } }));
    log('sepManifest', await fetch('sep/manifest.json').then(r => r.ok ? r.json() : 'HTTP ' + r.status).then(j => typeof j === 'string' ? j : true).catch(e => String(e)));
    log('sepModel', await fetch('sep/spleeter4_vocals.bin').then(r => r.arrayBuffer()).then(b => b.byteLength > 1e7).catch(e => String(e)));
    log('wasm', await fetch('sep/ort-wasm-simd-threaded.wasm').then(r => r.arrayBuffer()).then(b => WebAssembly.compile(b)).then(() => true).catch(e => String(e)));
    log('engineFile', await new Promise(r => { try { const w = new Worker('engine.worker.js'); w.onerror = e => r('error ' + (e.message || '')); setTimeout(() => { w.terminate(); r(true); }, 2000); } catch (e) { r(String(e)); } }));

    // a 12-second stereo test song: chords, a bass line and a kick, 48 kHz 16-bit
    const sr = 48000, n = sr * 12, buf = new ArrayBuffer(44 + n * 4), v = new DataView(buf);
    const str = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
    str(0, 'RIFF'); v.setUint32(4, 36 + n * 4, true); str(8, 'WAVE'); str(12, 'fmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 2, true);
    v.setUint32(24, sr, true); v.setUint32(28, sr * 4, true); v.setUint16(32, 4, true); v.setUint16(34, 16, true); str(36, 'data'); v.setUint32(40, n * 4, true);
    const chords = [[220, 277.2, 329.6], [196, 246.9, 293.7], [174.6, 220, 261.6], [196, 246.9, 293.7]];
    for (let i = 0; i < n; i++) {
      const t = i / sr, c = chords[Math.floor(t / 3) % 4], beat = t % 0.5;
      let l = 0; for (const f of c) l += Math.sin(2 * Math.PI * f * t) * 0.12;
      const bass = Math.sin(2 * Math.PI * c[0] / 2 * t) * 0.2, kick = beat < 0.12 ? Math.sin(2 * Math.PI * (60 + 90 * Math.exp(-beat * 40)) * beat) * Math.exp(-beat * 25) * 0.5 : 0;
      const hat = (Math.random() * 2 - 1) * (t % 0.25 < 0.02 ? 0.06 : 0.004);
      const L = l + bass + kick + hat, Rr = l * 0.9 + bass + kick - hat;
      v.setInt16(44 + i * 4, Math.max(-1, Math.min(1, L)) * 32767, true); v.setInt16(46 + i * 4, Math.max(-1, Math.min(1, Rr)) * 32767, true);
    }
    const file = new File([buf], 'iPhone Test Song.wav', { type: 'audio/wav' });
    const dt = new DataTransfer(); dt.items.add(file); const fi = $('fileIn'); fi.files = dt.files; fi.dispatchEvent(new Event('change', { bubbles: true }));
    const run = await until(() => { const b = $('runBtn'); return b && !b.disabled && b; }, 60000);
    log('songLoaded', !!run);
    if (!run) throw new Error('the test song was not accepted');
    const saved = []; addEventListener('gd-ios-saved', e => saved.push(e.detail));
    run.click();
    const save = await until(() => { const b = $('saveBtn'); return b && !b.disabled && b; }, 600000);
    log('rendered', !!save);
    if (!save) throw new Error('mastering did not finish in 10 minutes' + (visible($('gate')) ? ' (the access-token screen is showing)' : ''));
    const tiles = [...document.querySelectorAll('.tile, .res-tile, [data-file]')].map(el => el.textContent.replace(/\s+/g, ' ').trim()).filter(Boolean).slice(0, 6);
    log('results', tiles);
    save.click();
    log('savedFiles', (await until(() => saved.length && !document.querySelector('#gdSaveCard [data-t]')?.textContent.startsWith('Saving') && saved, 120000)) || []);
    R.ok = R.bridge && R.localStorage === true && R.indexedDB === true && R.sepManifest === true && R.sepModel === true && R.wasm === true && R.rendered && R.savedFiles.length > 0;
  } catch (e) { log('error', String(e && e.message || e)); }
  log('seconds', Math.round((Date.now() - t0) / 1000));
  return JSON.stringify(R, null, 2);
};
