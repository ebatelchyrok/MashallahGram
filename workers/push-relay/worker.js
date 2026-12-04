// MashallahGram push relay — Cloudflare Worker prototype (SAM-10 spike).
// NOT production: single subscription key, single-record decrypt, no replay
// protection. Requires secrets: BARK_SERVER, BARK_KEY, SUB_PRIV_JWK, SUB_AUTH.
// Route: Telegram WebPush/SimplePush -> POST Bark /push -> tap opens fork.

function b64uToBytes(s) {
  s = s.replace(/-/g, "+").replace(/_/g, "/");
  while (s.length % 4) s += "=";
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function hkdfIkm(auth, ecdhSecret) {
  const keymat = new Uint8Array(auth.length + ecdhSecret.byteLength);
  keymat.set(auth, 0);
  keymat.set(new Uint8Array(ecdhSecret), auth.length);
  const base = await crypto.subtle.importKey("raw", keymat, "HKDF", false, ["deriveBits"]);
  return crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(0), info: new TextEncoder().encode("WebPush: info\0") },
    base, 256);
}

// RFC 8291 aes128gcm, single record (Telegram payloads are small).
async function webpushDecrypt(buf, headers, env) {
  const salt = b64uToBytes(headers.get("encryption").split(",").map(p => p.trim())
    .find(p => p.startsWith("salt=")).slice(5));
  const dhParam = headers.get("crypto-key").split(",").map(p => p.trim())
    .find(p => p.startsWith("dh=")).slice(3);
  const priv = await crypto.subtle.importKey("jwk", JSON.parse(env.SUB_PRIV_JWK),
    { name: "ECDH", namedCurve: "P-256" }, false, ["deriveBits"]);
  const pub = await crypto.subtle.importKey("raw", b64uToBytes(dhParam),
    { name: "ECDH", namedCurve: "P-256" }, false, []);
  const ecdh = await crypto.subtle.deriveBits({ name: "ECDH", public: pub }, priv, 256);
  const ikm = await hkdfIkm(b64uToBytes(env.SUB_AUTH), ecdh);
  const data = new Uint8Array(buf);
  const rs = new DataView(data.buffer).getUint32(16);
  const idlen = data[20];
  const keyid = data.slice(21, 21 + idlen);
  const cekInfo = new Uint8Array([...new TextEncoder().encode("Content-Encoding: aes128gcm\0P-256\0"), keyid.length, ...keyid]);
  const cekBase = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  const cek = await crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt, info: cekInfo }, cekBase, 128);
  const nonceInfo = new Uint8Array([...new TextEncoder().encode("Content-Encoding: nonce\0P-256\0"), keyid.length, ...keyid]);
  const nonce = await crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt, info: nonceInfo }, cekBase, 96);
  const ct = data.slice(21 + idlen, 21 + idlen + rs - 16);
  const key = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["decrypt"]);
  const pt = new Uint8Array(await crypto.subtle.decrypt({ name: "AES-GCM", iv: nonce }, key, ct));
  let end = pt.length;
  while (end > 0 && pt[end - 1] === 0) end--; // strip padding, keep 0x02 delim out
  return pt.slice(0, Math.max(0, end - 1)).buffer;
}

function deepLink(p) {
  const mid = p.msg_id || p.message_id;
  if (p.from_id && mid) return `tg://openmessage?user_id=${p.from_id}&message_id=${mid}`;
  if (p.chat_id && mid) return `tg://openmessage?chat_id=${p.chat_id}&message_id=${mid}`;
  if (p.channel_id && mid) return `tg://openmessage?channel_id=${p.channel_id}&message_id=${mid}`;
  return null;
}

export default {
  async fetch(req, env) {
    const acct = new URL(req.url).searchParams.get("acct") || "default";
    let title = "MashallahGram", body = "New message", url = null;
    if (req.method === "POST") {
      const buf = await req.arrayBuffer();
      if (buf.byteLength > 0) {
        try {
          const raw = await webpushDecrypt(buf, req.headers, env);
          const p = JSON.parse(new TextDecoder().decode(raw));
          body = p.alert || p["loc-key"] || p.body || body;
          url = p.url || deepLink(p);
        } catch (e) { body = "New message"; } // Simple Push or undecryptable
      }
    }
    await fetch(env.BARK_SERVER + "/push", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ device_key: env.BARK_KEY, title, body, url, sound: "default", group: acct }),
    });
    return new Response("ok");
  }
};
