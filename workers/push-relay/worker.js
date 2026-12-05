// MashallahGram push relay — Cloudflare Worker prototype (SAM-10/20/21).
// NOT production: no replay protection beyond a short KV dedupe window.
// Secrets: BARK_SERVER, BARK_KEY, SUB_PRIV_JWK, SUB_PUB (b64url 65-byte uncompressed P-256), SUB_AUTH, ADMIN_TOKEN.
// KV binding: CONFIG (mode/schedule/exceptions). Fallback: CONFIG_JSON env.
//
// Push path: Telegram WebPush(token_type=10, aes128gcm RFC 8291) or
// SimplePush(token_type=4, empty POST / GET ?v=<n>) -> Bark POST /push.
// Admin (fork settings, Bearer ADMIN_TOKEN): POST /admin/mode,
// GET /admin/config, POST /admin/config. See docs/fork/push-modes.md.

const DEFAULT_CONFIG = {
  mode: "normal",              // base mode: "normal" | "fast"
  timezone: "Europe/Kyiv",
  schedule: [],                // [{from:"09:00", to:"23:00", mode:"fast", days:[1,2,3,4,5]}] days 0=Sun..6=Sat
  exceptions: { alwaysFast: [], alwaysNormal: [] },  // peer id strings
};

async function loadConfig(env) {
  if (env.CONFIG) {
    const stored = await env.CONFIG.get("push-config", "json");
    if (stored) return { ...DEFAULT_CONFIG, ...stored };
  }
  if (env.CONFIG_JSON) {
    try { return { ...DEFAULT_CONFIG, ...JSON.parse(env.CONFIG_JSON) }; } catch (e) { /* fall through */ }
  }
  return { ...DEFAULT_CONFIG };
}

async function saveConfig(env, cfg) {
  if (env.CONFIG) await env.CONFIG.put("push-config", JSON.stringify(cfg));
  // No KV (local dev): caller must persist CONFIG_JSON manually.
}

function nowInTz(timezone) {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: timezone, hour: "2-digit", minute: "2-digit", weekday: "short",
    hourCycle: "h23",
  }).formatToParts(new Date());
  const get = (t) => parts.find((p) => p.type === t).value;
  const dayMap = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };
  const hm = get("hour") + ":" + get("minute");
  // en-GB weekday short may come as "Mon" — slice to 3 letters.
  return { hm, day: dayMap[get("weekday").slice(0, 3)] ?? -1 };
}

function inWindow(hm, from, to) {
  if (from <= to) return hm >= from && hm < to;
  return hm >= from || hm < to; // overnight
}

function resolveMode(cfg, peerKey) {
  if (peerKey) {
    const k = String(peerKey);
    if ((cfg.exceptions.alwaysFast || []).includes(k)) return { mode: "fast", why: "exception-fast" };
    if ((cfg.exceptions.alwaysNormal || []).includes(k)) return { mode: "normal", why: "exception-normal" };
  }
  if (cfg.ttlUntil && Date.now() < cfg.ttlUntil) return { mode: cfg.ttlMode || "fast", why: "override" };
  if (cfg.schedule && cfg.schedule.length) {
    const { hm, day } = nowInTz(cfg.timezone || "Europe/Kyiv");
    for (const s of cfg.schedule) {
      if (s.days && !s.days.includes(day)) continue;
      if (inWindow(hm, s.from, s.to)) return { mode: s.mode, why: "schedule" };
    }
  }
  return { mode: cfg.mode || "normal", why: "base" };
}

function b64uToBytes(s) {
  s = s.replace(/-/g, "+").replace(/_/g, "/");
  while (s.length % 4) s += "=";
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

// RFC 8291 §3.3 IKM: PRK = Extract(salt=auth, IKM=ecdh), IKM = Expand(PRK, key_info, 32),
// key_info = "WebPush: info" || 0x00 || ua_pub || as_pub (65-byte uncompressed P-256 each).
// WebCrypto has no Expand-only call, but L=32 is exactly one HMAC block, so T(1) is the answer.
async function hkdfIkm(auth, ecdhSecret, uaPub, asPub) {
  for (const k of [uaPub, asPub]) {
    if (k.length !== 65 || k[0] !== 4) throw new Error("bad P-256 public key");
  }
  const authKey = await crypto.subtle.importKey("raw", auth, { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const prk = new Uint8Array(await crypto.subtle.sign("HMAC", authKey, ecdhSecret));
  const info = new Uint8Array([...new TextEncoder().encode("WebPush: info\0"), ...uaPub, ...asPub, 0x01]);
  const prkKey = await crypto.subtle.importKey("raw", prk, { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return (await crypto.subtle.sign("HMAC", prkKey, info)).slice(0, 32);
}

// RFC 8291 aes128gcm, single record (Telegram payloads are small).
async function webpushDecrypt(buf, headers, env) {
  const salt = b64uToBytes(headers.get("encryption").split(",").map((p) => p.trim())
    .find((p) => p.startsWith("salt=")).slice(5));
  const dhParam = headers.get("crypto-key").split(",").map((p) => p.trim())
    .find((p) => p.startsWith("dh=")).slice(3);
  const priv = await crypto.subtle.importKey("jwk", JSON.parse(env.SUB_PRIV_JWK),
    { name: "ECDH", namedCurve: "P-256" }, false, ["deriveBits"]);
  if (!env.SUB_PUB) throw new Error("SUB_PUB not configured");
  const asPub = b64uToBytes(dhParam);
  const pub = await crypto.subtle.importKey("raw", asPub,
    { name: "ECDH", namedCurve: "P-256" }, false, []);
  const ecdh = await crypto.subtle.deriveBits({ name: "ECDH", public: pub }, priv, 256);
  const ikm = await hkdfIkm(b64uToBytes(env.SUB_AUTH), ecdh, b64uToBytes(env.SUB_PUB), asPub);
  const data = new Uint8Array(buf);
  const rs = new DataView(data.buffer).getUint32(16);
  const idlen = data[20];
  if (rs < 18 || data.length < 21 + idlen + rs) throw new Error("record too short");
  const keyid = data.slice(21, 21 + idlen);
  const cekInfo = new Uint8Array([...new TextEncoder().encode("Content-Encoding: aes128gcm\0P-256\0"), keyid.length, ...keyid]);
  const cekBase = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  const cek = await crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt, info: cekInfo }, cekBase, 128);
  const nonceInfo = new Uint8Array([...new TextEncoder().encode("Content-Encoding: nonce\0P-256\0"), keyid.length, ...keyid]);
  const nonce = await crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt, info: nonceInfo }, cekBase, 96);
  // Single record: everything past the header is ciphertext+tag (WebCrypto splits the tag itself).
  const ct = data.slice(21 + idlen);
  const key = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["decrypt"]);
  const pt = new Uint8Array(await crypto.subtle.decrypt({ name: "AES-GCM", iv: nonce }, key, ct));
  let end = pt.length;
  while (end > 0 && pt[end - 1] === 0) end--; // strip zero padding
  if (end === 0 || pt[end - 1] !== 2) throw new Error("bad padding delimiter");
  return pt.slice(0, end - 1).buffer;
}

function deepLink(p) {
  const mid = p.msg_id || p.message_id;
  if (p.from_id && mid) return `tg://openmessage?user_id=${p.from_id}&message_id=${mid}`;
  if (p.chat_id && mid) return `tg://openmessage?chat_id=${p.chat_id}&message_id=${mid}`;
  if (p.channel_id && mid) return `tg://openmessage?channel_id=${p.channel_id}&message_id=${mid}`;
  return null;
}

function peerKeyOf(p) {
  return p.from_id || p.chat_id || p.channel_id || null;
}

function unauthorized() {
  return new Response("unauthorized", { status: 401 });
}

// Constant-time compare: no early exit on first mismatch.
function bearerOk(got, want) {
  if (typeof got !== "string" || typeof want !== "string") return false;
  const a = new TextEncoder().encode(got), b = new TextEncoder().encode(want);
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a[i] ^ b[i];
  return d === 0;
}

async function readJson(req) {
  try { return await req.json(); } catch (e) { return null; }
}

function validConfigPatch(body) {
  if (body === null || typeof body !== "object" || Array.isArray(body)) return false;
  if (body.mode !== undefined && body.mode !== "fast" && body.mode !== "normal") return false;
  if (body.timezone !== undefined && typeof body.timezone !== "string") return false;
  if (body.schedule !== undefined) {
    if (!Array.isArray(body.schedule)) return false;
    for (const s of body.schedule) {
      if (!s || typeof s.from !== "string" || typeof s.to !== "string" || typeof s.mode !== "string") return false;
      if (s.mode !== "fast" && s.mode !== "normal") return false;
      if (s.days !== undefined && !Array.isArray(s.days)) return false;
    }
  }
  if (body.exceptions !== undefined) {
    if (!body.exceptions || typeof body.exceptions !== "object") return false;
    for (const k of ["alwaysFast", "alwaysNormal"]) {
      if (body.exceptions[k] !== undefined && !Array.isArray(body.exceptions[k])) return false;
    }
  }
  return true;
}

async function handleAdmin(req, env, url) {
  if (!env.ADMIN_TOKEN) return unauthorized(); // fail closed: never accept "Bearer undefined"
  if (!bearerOk(req.headers.get("authorization") || "", `Bearer ${env.ADMIN_TOKEN}`)) return unauthorized();
  const cfg = await loadConfig(env);
  if (url.pathname === "/admin/mode" && req.method === "POST") {
    const body = await readJson(req);
    if (!body || (body.mode !== "fast" && body.mode !== "normal")) {
      return new Response("bad mode", { status: 400 });
    }
    if (body.ttlMinutes) {
      const ttl = Number(body.ttlMinutes);
      if (!Number.isFinite(ttl) || ttl <= 0) return new Response("bad ttl", { status: 400 });
      cfg.ttlMode = body.mode;
      cfg.ttlUntil = Date.now() + ttl * 60000;
    } else {
      cfg.mode = body.mode;
      delete cfg.ttlMode;
      delete cfg.ttlUntil;
    }
    await saveConfig(env, cfg);
    return Response.json({ ok: true, effectiveMode: resolveMode(cfg, null).mode });
  }
  if (url.pathname === "/admin/config" && req.method === "GET") {
    return Response.json({ ...cfg, effectiveMode: resolveMode(cfg, null).mode });
  }
  if (url.pathname === "/admin/config" && req.method === "POST") {
    const body = await readJson(req);
    if (!validConfigPatch(body)) return new Response("bad config", { status: 400 });
    // Preserve a live ttl override unless the patch says otherwise.
    const next = { ...DEFAULT_CONFIG, ...cfg, ...body };
    await saveConfig(env, next);
    return Response.json({ ok: true, effectiveMode: resolveMode(next, null).mode });
  }
  return new Response("not found", { status: 404 });
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname.startsWith("/admin/")) return handleAdmin(req, env, url);

    const acct = url.searchParams.get("acct") || "default";
    const receipt_ts = Date.now();
    let title = "MashallahGram", body = "New message", target = null, peer = null, dedupeId = null;
    if (req.method === "POST") {
      const buf = await req.arrayBuffer();
      if (buf.byteLength > 0) {
        try {
          const raw = await webpushDecrypt(buf, req.headers, env);
          const p = JSON.parse(new TextDecoder().decode(raw));
          body = p.alert || p["loc-key"] || p.body || body;
          target = p.url || deepLink(p);
          peer = peerKeyOf(p);
          // Dedupe only on real message ids. A constant `version` fallback would drop
          // distinct pushes as duplicates; unknown schemas skip dedupe (fail-open: a
          // duplicate is better than a silently lost push).
          dedupeId = p.msg_id || p.message_id || null;
        } catch (e) {
          // Simple Push or undecryptable: fall back, but say why.
          console.log(JSON.stringify({ evt: "decrypt-fallback", acct, err: String((e && e.message) || e) }));
          body = "New message";
        }
      }
    } else {
      dedupeId = url.searchParams.get("v"); // Simple Push version ping
    }

    // Dedupe dual-registered channels (token_type 10 + 4) in a short window.
    // No KV (local dev): dedupe skipped, dual pushes may double-deliver.
    if (dedupeId && env.CONFIG) {
      const seenKey = `seen:${acct}:${dedupeId}`;
      if (await env.CONFIG.get(seenKey)) {
        console.log(JSON.stringify({ evt: "dedupe-skip", acct, dedupeId, receipt_ts }));
        return new Response("duplicate", { status: 200 });
      }
      await env.CONFIG.put(seenKey, "1", { expirationTtl: 300 });
    }

    if (!env.BARK_SERVER || !env.BARK_KEY) {
      console.log(JSON.stringify({ evt: "push-misconfigured", acct, receipt_ts }));
      return new Response("push misconfigured", { status: 500 });
    }
    const cfg = await loadConfig(env);
    const { mode, why } = resolveMode(cfg, peer);
    const level = mode === "fast" ? "timeSensitive" : "active";
    const barkBase = env.BARK_SERVER.replace(/\/+$/, "");
    let barkResp;
    try {
      barkResp = await fetch(barkBase + "/push", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ device_key: env.BARK_KEY, title, body, url: target, sound: "default", group: acct, level }),
      });
    } catch (e) {
      // DNS/TLS/timeout: same 502 contract as a Bark non-2xx, so the sender retries.
      console.log(JSON.stringify({ evt: "bark-error", acct, receipt_ts, err: String((e && e.message) || e) }));
      return new Response("bark unreachable", { status: 502 });
    }
    console.log(JSON.stringify({ evt: "push", acct, mode, why, receipt_ts, bark_status: barkResp.status }));
    // Non-2xx from Bark = push lost: 502 so the sender retries.
    if (!barkResp.ok) return new Response("bark failed", { status: 502 });
    return new Response("ok");
  }
};
