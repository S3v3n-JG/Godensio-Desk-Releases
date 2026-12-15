// usage: node pem-to-der.mjs <key-file> <cert-file> <key.der> <cert.der>
// Turns the signing key and certificate (as kept in the GitHub secrets) into the DER files apksigner reads.
// Accepts PEM (PKCS#8, PKCS#1 or EC), PEM saved with "\n" written out, bare base64 of the DER, or a whole
// file that was base64-encoded once more. Never prints key material; on failure it describes the format only.
import { readFileSync, writeFileSync } from 'node:fs';
import { createPrivateKey, X509Certificate } from 'node:crypto';
const [, , keyIn, certIn, keyOut, certOut] = process.argv;

function clean(s) {
  s = s.replace(/^﻿/, '').trim().replace(/^["']|["']$/g, '').trim();
  if (!s.includes('\n') && s.includes('\\n')) s = s.replace(/\\n/g, '\n');
  return s.replace(/\r/g, '');
}
function variants(raw) {
  const s = clean(raw), out = [s];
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
  return `${s.length} chars, ${s.split('\n').length} lines, ${m ? 'PEM type ' + m[1].replace(/ /g, '_') : 'no PEM header'}, literal-backslash-n=${s.includes('\\n')}`;
}
function readKey(raw) {
  for (const v of variants(raw)) {
    const tries = typeof v === 'string' ? [v + '\n'] : [{ key: v, format: 'der', type: 'pkcs8' }, { key: v, format: 'der', type: 'pkcs1' }, { key: v, format: 'der', type: 'sec1' }];
    for (const t of tries) { try { return createPrivateKey(t); } catch { } }
  }
  throw new Error('key not readable (' + describe(raw) + ')');
}
function readCert(raw) {
  for (const v of variants(raw)) { try { return new X509Certificate(typeof v === 'string' ? v + '\n' : v); } catch { } }
  throw new Error('certificate not readable (' + describe(raw) + ')');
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
