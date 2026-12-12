// usage: node sign-apk.mjs <unsigned.apk> <signed.apk> <key8.pem> <cert.pem>
// Signs the Teacher Desk APK (v2 signature, SHA-256). Run from a folder where apk_sign_ts@1.0.1 is installed.
import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
const { ApkSigner, SigningKey } = await import(pathToFileURL(process.cwd() + '/node_modules/apk_sign_ts/dist/index.js').href);
const [, , inp, out, key, cert] = process.argv;
const signer = new ApkSigner({ signingKey: SigningKey.fromPEM(readFileSync(key, 'utf8'), readFileSync(cert, 'utf8')), digestAlgorithm: 'SHA-256' });
const { signedApk } = await signer.sign(new Uint8Array(readFileSync(inp)));
writeFileSync(out, signedApk); console.log('signed', signedApk.length);
