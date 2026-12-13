// Round-trip + RFC cross-check harness for worker.js crypto (SAM-10).
// Usage: node workers/push-relay/worker.test.mjs   (exit 0 = all pass)
// Runs in CI-auto gates on ubuntu. Imports the REAL worker module (appended
// re-export) — no copied logic, except the independent encrypt side built
// on node:crypto (not WebCrypto).
import { readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { pathToFileURL, fileURLToPath } from "node:url";
import { createHmac, createECDH, randomBytes, createCipheriv, hkdfSync } from "node:crypto";

const HERE = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(HERE, "worker.js"), "utf8");
const modPath = join(tmpdir(), "mg-worker-under-test.mjs");
writeFileSync(modPath, src + "\nexport { hkdfIkm, webpushDecrypt, b64uToBytes };\n");
const { hkdfIkm, webpushDecrypt, b64uToBytes } = await import(pathToFileURL(modPath).href);

let pass = 0;
function ok(cond, name) {
  if (!cond) { console.error("FAIL:", name); process.exitCode = 1; }
  else { pass++; console.log("ok:", name); }
}
const b64u = (b) => Buffer.from(b).toString("base64url");
const ubytes = (b) => new Uint8Array(b);

// ---- A. hkdfIkm vs independent node:crypto construction (RFC 8291 §3.3) ----
{
  const auth = ubytes(randomBytes(16));
  const ecdh = ubytes(randomBytes(32)).buffer;
  const ua = ubytes(Buffer.concat([Buffer.from([4]), randomBytes(64)]));
  const as = ubytes(Buffer.concat([Buffer.from([4]), randomBytes(64)]));
  const got = Buffer.from(await hkdfIkm(auth, ecdh, ua, as));
  const prk = createHmac("sha256", Buffer.from(auth)).update(Buffer.from(ecdh)).digest();
  const info = Buffer.concat([Buffer.from("WebPush: info\0", "utf8"), Buffer.from(ua), Buffer.from(as), Buffer.from([1])]);
  const want = createHmac("sha256", prk).update(info).digest().subarray(0, 32);
  ok(got.equals(want) && got.length === 32, "hkdfIkm matches node:crypto RFC 8291 construction");
  let threw = false;
  try { await hkdfIkm(auth, ecdh, ubytes(randomBytes(33)), as); } catch { threw = true; }
  ok(threw, "hkdfIkm rejects short public key");
}

// ---- B. full encrypt (node:crypto, RFC 8188) -> webpushDecrypt round-trip ----
const PLAINTEXT = JSON.stringify({ msg_id: 123, from_id: 456, alert: "hi" });
let env, headers, record;
{
  // Receiver (subscription) keys via WebCrypto -> env shape the worker expects.
  const recv = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
  const jwk = await crypto.subtle.exportKey("jwk", recv.privateKey);
  const rawPub = new Uint8Array(await crypto.subtle.exportKey("raw", recv.publicKey));
  const SUB_AUTH = randomBytes(16);
  env = { SUB_PRIV_JWK: JSON.stringify(jwk), SUB_PUB: b64u(rawPub), SUB_AUTH: b64u(SUB_AUTH) };
  // Sender (ephemeral) via node:crypto ECDH — cross-implementation check.
  const ecdhS = createECDH("prime256v1"); ecdhS.generateKeys();
  const ecdhSecret = ecdhS.computeSecret(Buffer.from(rawPub));
  const asPub = ecdhS.getPublicKey();
  // IKM per RFC 8291, independent path (node:crypto only).
  const prk = createHmac("sha256", SUB_AUTH).update(ecdhSecret).digest();
  const keyInfo = Buffer.concat([Buffer.from("WebPush: info\0"), Buffer.from(rawPub), asPub, Buffer.from([1])]);
  const ikm = createHmac("sha256", prk).update(keyInfo).digest().subarray(0, 32);
  // RFC 8188 aes128gcm record.
  const salt = randomBytes(16), keyid = randomBytes(8);
  const pt = Buffer.concat([Buffer.from(PLAINTEXT), Buffer.from([2])]);
  const padLen = 16 - (pt.length % 16 || 16);
  const padded = Buffer.concat([pt, Buffer.alloc(padLen)]);
  const rs = padded.length + 16;
  const cekInfo = Buffer.concat([Buffer.from("Content-Encoding: aes128gcm\0P-256\0"), Buffer.from([keyid.length]), keyid]);
  const nonceInfo = Buffer.concat([Buffer.from("Content-Encoding: nonce\0P-256\0"), Buffer.from([keyid.length]), keyid]);
  const cek = hkdfSync("sha256", ikm, salt, cekInfo, 16);
  const nonce = hkdfSync("sha256", ikm, salt, nonceInfo, 12);
  const cipher = createCipheriv("aes-128-gcm", cek, nonce);
  const ct = Buffer.concat([cipher.update(padded), cipher.final(), cipher.getAuthTag()]);
  const hdr = Buffer.alloc(21 + keyid.length);
  salt.copy(hdr, 0); hdr.writeUInt32BE(rs, 16); hdr[20] = keyid.length; keyid.copy(hdr, 21);
  record = Buffer.concat([hdr, ct]);
  headers = new Headers({
    encryption: `salt=${b64u(salt)}`,
    "crypto-key": `dh=${b64u(asPub)}`,
  });
  const raw = await webpushDecrypt(record.buffer.slice(record.byteOffset, record.byteOffset + record.byteLength), headers, env);
  ok(Buffer.from(raw).toString() === PLAINTEXT, "webpushDecrypt round-trips an RFC 8188 record");
}

// ---- C. guards throw (caller falls back to generic push) ----
{
  const good = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);
  let t = false;
  try { await webpushDecrypt(good(record.subarray(0, 30)), headers, env); } catch { t = true; }
  ok(t, "truncated record throws");
  t = false;
  try { await webpushDecrypt(good(record), headers, { ...env, SUB_PUB: undefined }); } catch { t = true; }
  ok(t, "missing SUB_PUB throws");
  // Flip the 0x02 delimiter to 0x03 by re-encrypting tampered plaintext is overkill;
  // instead corrupt the last plaintext byte path: wrong key must fail auth.
  t = false;
  const badEnv = { ...env, SUB_AUTH: b64u(randomBytes(16)) };
  try { await webpushDecrypt(good(record), headers, badEnv); } catch { t = true; }
  ok(t, "wrong auth secret fails (GCM auth)");
}

// ---- D. handler contracts (stubbed fetch/KV) ----
{
  const worker = (await import(pathToFileURL(modPath).href)).default;
  const kv = new Map();
  const KV = { get: async (k) => kv.get(k) ?? null, put: async (k, v) => { kv.set(k, v); } };
  // D1. unset ADMIN_TOKEN fails closed (even for "Bearer undefined").
  {
    const r = await worker.fetch(new Request("https://w/push/../admin/config"), { CONFIG: KV });
    const r2 = await worker.fetch(new Request("https://w/admin/config", {
      headers: { authorization: "Bearer undefined" } }), { CONFIG: KV });
    ok(r.status === 401 && r2.status === 401, "admin without ADMIN_TOKEN is 401 (fail closed)");
  }
  // D2. bad ttlMinutes rejected.
  {
    const env2 = { CONFIG: KV, ADMIN_TOKEN: "s3cret" };
    const r = await worker.fetch(new Request("https://w/admin/mode", {
      method: "POST", headers: { authorization: "Bearer s3cret", "content-type": "application/json" },
      body: JSON.stringify({ mode: "fast", ttlMinutes: "abc" }) }), env2);
    ok(r.status === 400, "non-numeric ttlMinutes is 400");
    const r2 = await worker.fetch(new Request("https://w/admin/mode", {
      method: "POST", headers: { authorization: "Bearer s3cret", "content-type": "application/json" },
      body: JSON.stringify({ mode: "fast", ttlMinutes: 30 }) }), env2);
    ok(r2.status === 200, "numeric ttlMinutes accepted");
  }
  // D3. Bark transport failure -> 502 (retry contract), not 500.
  {
    const realFetch = globalThis.fetch;
    const env3 = { BARK_SERVER: "https://bark.example/", BARK_KEY: "k", CONFIG: KV };
    let seenUrl = "";
    globalThis.fetch = async (u) => { seenUrl = String(u); throw new TypeError("boom"); };
    const r = await worker.fetch(new Request("https://w/push?acct=t", { method: "GET" }), env3);
    ok(r.status === 502, "throwing Bark fetch maps to 502");
    ok(!seenUrl.includes("//push"), "trailing slash stripped from BARK_SERVER");
    globalThis.fetch = async () => ({ ok: false, status: 500 });
    const r2 = await worker.fetch(new Request("https://w/push?acct=t", { method: "GET" }), env3);
    ok(r2.status === 502, "Bark 500 maps to 502");
    globalThis.fetch = async () => ({ ok: true, status: 200 });
    const r3 = await worker.fetch(new Request("https://w/push?acct=t", { method: "GET" }), env3);
    ok(r3.status === 200, "Bark 200 maps to 200 ok");
    globalThis.fetch = realFetch;
  }
}

console.log(`\n${pass} assertions passed${process.exitCode ? " (WITH FAILURES)" : ""}`);
