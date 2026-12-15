// usage: node pem-to-der.mjs <key-file> <cert-file> <key.der> <cert.der>
// Turns the signing key and certificate (as kept in the GitHub secrets) into the DER files apksigner reads.
// Accepts PEM (PKCS#8, PKCS#1 or EC), PEM saved with "\n" written out, bare base64 of the DER, or a whole
// file that was base64-encoded once more. Never prints key material; on failure it describes the format only.
import { readFileSync, writeFileSync } from 'node:fs';
import { createPrivateKey, X509Certificate } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { existsSync } from 'node:fs';
let forge = null; // lenient fallback reader, installed next to the script by the workflow
const fp = process.cwd() + '/node_modules/node-forge/lib/index.js';
if (existsSync(fp)) forge = (await import(pathToFileURL(fp).href)).default;
let lastErr = '';
const [, , keyIn, certIn, keyOut, certOut] = process.argv;

function clean(s) {
  s = s.replace(/^﻿/, '').trim().replace(/^["']|["']$/g, '').trim();
  if (!s.includes('\n') && s.includes('\\n')) s = s.replace(/\\n/g, '\n');
  return s.replace(/\r/g, '');
}
/** Rebuild a PEM block from its base64 body only: drops indentation, stray spaces and extra lines. */
function rewrap(s) {
  const m = s.match(/-----BEGIN ([A-Z0-9 ]+)-----([\s\S]*?)-----END \1-----/);
  if (!m) return null;
  const body = m[2].split('\n').filter(l => !/:/.test(l)).join('').replace(/[^A-Za-z0-9+/=]/g, '');
  return { type: m[1], pem: `-----BEGIN ${m[1]}-----\n${body.match(/.{1,64}/g).join('\n')}\n-----END ${m[1]}-----\n`, der: Buffer.from(body, 'base64') };
}
function variants(raw) {
  const s = clean(raw), out = [s];
  const r = rewrap(s);
  if (r) { out.push(r.pem); out.push(r.der); }
  if (!s.includes('-----BEGIN')) {
    const b = Buffer.from(s.replace(/\s+/g, ''), 'base64');
    out.push(b);                                      // bare base64 of DER
    const t = b.toString('utf8');
    if (t.includes('-----BEGIN')) out.push(clean(t));  // a PEM that was base64-encoded once more
  }
  return out;
}
function describe(raw) {
  const s = clean(raw);
  const m = s.match(/-----BEGIN ([A-Z0-9 ]+)-----/);
  const end = s.match(/-----END ([A-Z0-9 ]+)-----/);
  let info = `${s.length} chars, ${s.split('\n').length} lines, ${m ? 'PEM type ' + m[1].replace(/ /g, '_') : 'no PEM header'}, end line ${end ? end[1].replace(/ /g, '_') : 'MISSING'}`;
  // structure only, never content: body length, odd characters, and whether the outer length field matches
  const body = s.replace(/-----[A-Z0-9 ]+-----/g, '');
  const odd = (body.match(/[^A-Za-z0-9+/=\s]/g) || []).length;
  const der = Buffer.from(body.replace(/[^A-Za-z0-9+/=]/g, ''), 'base64');
  let outer = '?';
  if (der.length > 4 && der[0] === 0x30) outer = der[1] === 0x82 ? String(((der[2] << 8) | der[3]) + 4) : der[1] < 0x80 ? String(der[1] + 2) : 'long';
  info += `, body ${body.replace(/\s/g, '').length} b64 chars, ${odd} odd chars, ${der.length} bytes, starts ${der.length ? der[0].toString(16) : '-'}, declared ${outer} bytes`;
  return info;
}
function readKey(raw) {
  for (const v of variants(raw)) {
    const tries = typeof v === 'string' ? [v + '\n'] : [{ key: v, format: 'der', type: 'pkcs8' }, { key: v, format: 'der', type: 'pkcs1' }, { key: v, format: 'der', type: 'sec1' }];
    for (const t of tries) { try { return createPrivateKey(t); } catch (e) { lastErr = e.message; } }
  }
  if (forge) {
    for (const v of variants(raw)) {
      if (typeof v !== 'string') continue;
      try {
        const k = forge.pki.privateKeyFromPem(v);
        const der = Buffer.from(forge.asn1.toDer(forge.pki.wrapRsaPrivateKey(forge.pki.privateKeyToAsn1(k))).getBytes(), 'binary');
        return createPrivateKey({ key: der, format: 'der', type: 'pkcs8' });
      } catch (e) { lastErr = 'forge: ' + e.message; }
    }
  }
  throw new Error('key not readable (' + describe(raw) + '; ' + lastErr.slice(0, 160) + ')');
}
function readCert(raw) {
  for (const v of variants(raw)) { try { return new X509Certificate(typeof v === 'string' ? v + '\n' : v); } catch (e) { lastErr = e.message; } }
  if (forge) {
    for (const v of variants(raw)) {
      if (typeof v !== 'string') continue;
      try { return new X509Certificate(Buffer.from(forge.asn1.toDer(forge.pki.certificateToAsn1(forge.pki.certificateFromPem(v))).getBytes(), 'binary')); }
      catch (e) { lastErr = 'forge: ' + e.message; }
    }
  }
  throw new Error('certificate not readable (' + describe(raw) + '; ' + lastErr.slice(0, 160) + ')');
}
try {
  const key = readKey(readFileSync(keyIn, 'utf8'));
  writeFileSync(keyOut, key.export({ type: 'pkcs8', format: 'der' }));
  const cert = readCert(readFileSync(certIn, 'utf8'));
  writeFileSync(certOut, cert.raw);
  console.log('key', key.asymmetricKeyType, '/ certificate valid to', cert.validTo);
} catch (e) {
  console.log('::error::' + e.message);
  process.exit(1);
}
