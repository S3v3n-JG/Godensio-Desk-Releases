// usage: node pem-to-der.mjs <key.pem> <cert.pem> <key.der> <cert.der>
// Turns the signing key and certificate (as kept in the GitHub secrets) into the DER files apksigner reads.
// Accepts PKCS#8 or PKCS#1 keys, and secrets saved with "\n" written out instead of real line breaks.
import { readFileSync, writeFileSync } from 'node:fs';
import { createPrivateKey, X509Certificate } from 'node:crypto';
const [, , keyIn, certIn, keyOut, certOut] = process.argv;
const fix = s => { s = s.trim(); if (!s.includes('\n') && s.includes('\\n')) s = s.replace(/\\n/g, '\n'); return s + '\n'; };
const key = createPrivateKey(fix(readFileSync(keyIn, 'utf8')));
writeFileSync(keyOut, key.export({ type: 'pkcs8', format: 'der' }));
const cert = new X509Certificate(fix(readFileSync(certIn, 'utf8')));
writeFileSync(certOut, cert.raw);
console.log('key', key.asymmetricKeyType, 'cert', cert.subject.replace(/\n/g, ', '));
