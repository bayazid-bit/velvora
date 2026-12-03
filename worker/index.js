// Velvora AI gateway: verifies Firebase login, rotates free providers, falls back on errors/refusals.
const JWK = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
let keys;
const hits = new Map();
const b64u = s => { s = s.replace(/-/g, '+').replace(/_/g, '/'); while (s.length % 4) s += '='; return Uint8Array.from(atob(s), c => c.charCodeAt(0)); };
const dec = s => JSON.parse(new TextDecoder().decode(b64u(s)));
const json = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { 'Content-Type': 'application/json' } });
const REFUSAL = /^(i('| a)?m sorry|sorry,|i can('|no)t (help|assist|continue|comply|engage|write|provide|fulfil|create)|i cannot|i won't be able|i'm not able to|as an ai)/i;

async function verify(tok, env) {
  const [h, p, s] = tok.split('.');
  const hd = dec(h), pl = dec(p);
  if (pl.aud !== env.FIREBASE_PROJECT || pl.iss !== 'https://securetoken.google.com/' + env.FIREBASE_PROJECT || pl.exp < Date.now() / 1000 || !pl.sub) throw new Error('claims');
  if (!keys) keys = (await (await fetch(JWK)).json()).keys;
  const jwk = keys.find(k => k.kid === hd.kid);
  if (!jwk) { keys = undefined; throw new Error('kid'); }
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64u(s), new TextEncoder().encode(h + '.' + p)))) throw new Error('sig');
  return pl;
}

async function openai(url, key, model, sys, msgs, body = {}, max = 350) {
  const r = await fetch(url, { method: 'POST', headers: { Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ model, messages: [{ role: 'system', content: sys }, ...msgs], max_tokens: max, temperature: 0.9, ...body }) });
  if (!r.ok) throw new Error('http ' + r.status);
  const j = await r.json();
  const t = j.choices && j.choices[0] && j.choices[0].message && j.choices[0].message.content;
  if (!t || !t.trim()) throw new Error('empty');
  return t.trim();
}

async function gemini(key, model, sys, msgs) {
  const contents = msgs.map(m => ({ role: m.role === 'user' ? 'user' : 'model', parts: [{ text: m.content }] }));
  if (!contents.length || contents[0].role !== 'user') contents.unshift({ role: 'user', parts: [{ text: '(start)' }] });
  const cats = ['HARM_CATEGORY_HARASSMENT', 'HARM_CATEGORY_HATE_SPEECH', 'HARM_CATEGORY_SEXUALLY_EXPLICIT', 'HARM_CATEGORY_DANGEROUS_CONTENT'];
  const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
    method: 'POST', headers: { 'x-goog-api-key': key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ systemInstruction: { parts: [{ text: sys }] }, contents, generationConfig: { maxOutputTokens: 650, temperature: 0.9 },
      safetySettings: cats.map(c => ({ category: c, threshold: 'BLOCK_NONE' })) }) });
  if (!r.ok) throw new Error('http ' + r.status);
  const j = await r.json();
  const t = j.candidates && j.candidates[0] && j.candidates[0].content && (j.candidates[0].content.parts || []).map(p => p.text || '').join('');
  if (!t || !t.trim()) throw new Error('empty');
  return t.trim();
}

function splitReply(t) {
  let sugg = [];
  const m = t.match(/\[\[([\s\S]*?)\]\]\s*$/);
  if (m) {
    sugg = m[1].split('|').map(x => x.trim().replace(/^["'*]+|["'*]+$/g, '')).filter(x => x && x.length < 60).slice(0, 3);
    t = t.slice(0, m.index).trim();
  }
  t = t.replace(/\[\[[^\]]*$/, '').trim();
  return { t, sugg };
}

// provider health: skip a provider for 90 s after it fails, so users do not wait on dead models
const down = new Map();
const healthy = n => { const t = down.get(n); return !t || Date.now() > t; };
const markBad = n => down.set(n, Date.now() + 90000);

// free OpenRouter models change often: discover current ones hourly as a safety net
let orDyn = { t: 0, list: [] };
async function dynFree() {
  if (orDyn.list.length && Date.now() - orDyn.t < 3600000) return orDyn.list;
  try {
    const j = await (await fetch('https://openrouter.ai/api/v1/models')).json();
    const ids = (j.data || []).filter(m => /:free$/.test(m.id) && !/reason|think|vision|-vl|embed|guard|whisper|image|audio/i.test(m.id))
      .sort((x, y) => (y.context_length || 0) - (x.context_length || 0)).map(m => m.id).slice(0, 4);
    orDyn = { t: Date.now(), list: ids };
  } catch (e) { orDyn.t = Date.now(); }
  return orDyn.list;
}

async function plan(env, nsfw, sys, msgs) {
  let models = (env.OR_MODELS || '').split(',').map(s => s.trim()).filter(Boolean);
  if (env.OPENROUTER_KEY) { for (const m of await dynFree()) if (!models.includes(m)) models.push(m); models = models.slice(0, 6); }
  const or = models.map(m => ({ n: 'or:' + m,
    f: () => openai('https://openrouter.ai/api/v1/chat/completions', env.OPENROUTER_KEY, m, sys, msgs, {}, 550) }));
  const groq = env.GROQ_KEY ? [{ n: 'groq', f: () => openai('https://api.groq.com/openai/v1/chat/completions', env.GROQ_KEY, env.GROQ_MODEL || 'openai/gpt-oss-20b', sys, msgs, { reasoning_effort: 'low' }, 900) }] : [];
  const gem = env.GEMINI_KEY ? [{ n: 'gemini', f: () => gemini(env.GEMINI_KEY, env.GEMINI_MODEL || 'gemini-2.5-flash', sys, msgs) }] : [];
  const orOK = env.OPENROUTER_KEY ? or : [];
  const list = nsfw ? [...orOK, ...gem, ...groq]
    : (Math.random() < 0.5 ? [...groq, ...gem] : [...gem, ...groq]).concat(orOK);
  const ok = list.filter(p => healthy(p.n));
  return (ok.length ? ok : list).slice(0, 7);
}

// charge the user's coins here (as the user, so Firestore rules still apply). Returns true when it worked.
async function chargeUser(env, FS, sub, tok, kind, cost) {
  try {
    const tr = [{ fieldPath: 'coins', increment: { integerValue: String(-cost) } }];
    if (kind !== 'regen') tr.push({ fieldPath: 'msgCount', increment: { integerValue: '1' } });
    tr.push({ fieldPath: 'lastSeen', setToServerValue: 'REQUEST_TIME' });
    const r = await fetch(FS + ':commit', { method: 'POST', headers: { Authorization: 'Bearer ' + tok, 'Content-Type': 'application/json' },
      body: JSON.stringify({ writes: [{ update: { name: `projects/${env.FIREBASE_PROJECT}/databases/(default)/documents/users/${sub}` }, updateMask: { fieldPaths: [] }, updateTransforms: tr, currentDocument: { exists: true } }] }) });
    return r.ok;
  } catch (e) { return false; }
}

// ---------- image storage in Cloudflare KV (free, no card) ----------
const upHits = new Map();
const imgJson = (o, st = 200, h = {}) => new Response(JSON.stringify(o), { status: st, headers: { 'Content-Type': 'application/json', ...h } });

async function handleUpload(req, env, url, cors) {
  let pl;
  try { pl = await verify((req.headers.get('Authorization') || '').replace('Bearer ', ''), env); }
  catch (e) { return imgJson({ error: 'unauthorized' }, 401, cors); }
  if (!env.IMG) return imgJson({ error: 'storage not configured' }, 501, cors);
  const now = Date.now();
  const arr = (upHits.get(pl.sub) || []).filter(t => now - t < 3600000);
  if (arr.length >= 8) return imgJson({ error: 'limit' }, 429, cors);
  arr.push(now); upHits.set(pl.sub, arr);
  const buf = await req.arrayBuffer();
  if (buf.byteLength < 500 || buf.byteLength > 900 * 1024) return imgJson({ error: 'size' }, 413, cors);
  const u = new Uint8Array(buf); let ct = null;
  if (u[0] === 0xFF && u[1] === 0xD8 && u[2] === 0xFF) ct = 'image/jpeg';
  else if (u[0] === 0x89 && u[1] === 0x50 && u[2] === 0x4E && u[3] === 0x47) ct = 'image/png';
  else if (u[0] === 0x52 && u[1] === 0x49 && u[2] === 0x46 && u[3] === 0x46 && u[8] === 0x57 && u[9] === 0x45) ct = 'image/webp';
  if (!ct) return imgJson({ error: 'type' }, 415, cors);
  const kind = url.searchParams.get('kind') === 'avatar' ? 'avatar' : 'char';
  const key = kind === 'avatar' ? 'a-' + pl.sub : 'c-' + pl.sub.slice(0, 8) + '-' + crypto.randomUUID().replace(/-/g, '').slice(0, 10);
  try { await env.IMG.put(key, buf, { metadata: { ct, uid: pl.sub, t: now, kind } }); }
  catch (e) { return imgJson({ error: 'daily storage limit reached' }, 429, cors); }
  return imgJson({ url: url.origin + '/pic/' + key + '?v=' + now }, 200, cors);
}

async function handlePic(req, env, ctx, url, cors) {
  const key = url.pathname.slice(5);
  if (!/^[A-Za-z0-9_-]{3,80}$/.test(key)) return new Response('bad key', { status: 400 });
  if (!env.IMG) return new Response('storage not configured', { status: 501 });
  if (req.method === 'DELETE') {
    try {
      const pl = await verify((req.headers.get('Authorization') || '').replace('Bearer ', ''), env);
      if (pl.email !== env.ADMIN_EMAIL || !pl.email_verified) return new Response('forbidden', { status: 403, headers: cors });
    } catch (e) { return new Response('unauthorized', { status: 401, headers: cors }); }
    await env.IMG.delete(key);
    return new Response('deleted', { headers: cors });
  }
  if (req.method !== 'GET') return new Response('method', { status: 405 });
  const cacheKey = new Request(url.toString(), { method: 'GET' });
  let res = await caches.default.match(cacheKey);
  if (res) return res;
  const { value, metadata } = await env.IMG.getWithMetadata(key, 'arrayBuffer');
  if (!value) return new Response('not found', { status: 404 });
  res = new Response(value, { headers: { 'Content-Type': (metadata && metadata.ct) || 'image/jpeg', 'Cache-Control': 'public, max-age=21600', 'X-Content-Type-Options': 'nosniff', 'Access-Control-Allow-Origin': '*' } });
  ctx.waitUntil(caches.default.put(cacheKey, res.clone()));
  return res;
}

export default {
  async fetch(req, env, ctx) {
    const url = new URL(req.url);
    const cors = { 'Access-Control-Allow-Origin': env.SITE || '*', 'Access-Control-Allow-Headers': 'Authorization, Content-Type', 'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS' };
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (url.pathname.startsWith('/pic/')) return handlePic(req, env, ctx, url, cors);
    if (req.method !== 'POST') return new Response('ok');
    if (url.pathname === '/upload') return handleUpload(req, env, url, cors);
    let pl;
    const tok = (req.headers.get('Authorization') || '').replace('Bearer ', '');
    try { pl = await verify(tok, env); }
    catch (e) { return json({ error: 'unauthorized' }, 401); }
    const now = Date.now();
    const arr = (hits.get(pl.sub) || []).filter(t => now - t < 60000);
    if (arr.length >= 8) return json({ error: 'slow down' }, 429);
    arr.push(now); hits.set(pl.sub, arr);
    let b; try { b = await req.json(); } catch { return json({ error: 'bad' }, 400); }
    if (new URL(req.url).pathname === '/gen') {
      const idea = String(b.idea || '').slice(0, 300);
      if (/\b(child|children|minor|underage|teen|teenager|schoolgirl|schoolboy|loli|lolita|shota|preteen|toddler|infant)\b|\b(1[0-7]|[1-9])\s*(yo|y\/o|years?\s*old)/i.test(idea)) return json({ error: 'adults only' }, 400);
      const gsys = `You design fictional adult (18+) companion characters for a roleplay app. From the user's idea, output ONLY compact JSON with keys: name (string), tagline (max 60 chars), persona (max 450 chars: age 21+, personality, backstory, how they talk and how they treat the user), greeting (max 220 chars, the first message in character using *actions* in asterisks), tags (array of 1-3 from: Flirty, Romantic, Shy, Dominant, Fantasy, Roleplay, Anime, Gamer, Mentor, Friendly). The character must be an adult. No markdown, no commentary.`;
      for (const p of (await plan(env, false, gsys, [{ role: 'user', content: idea }])).slice(0, 4)) {
        try {
          const m = (await p.f()).match(/\{[\s\S]*\}/);
          if (!m) continue;
          const o = JSON.parse(m[0]);
          if (o.name && o.persona) return json({ name: String(o.name).slice(0, 40), tagline: String(o.tagline || '').slice(0, 80), persona: String(o.persona).slice(0, 600),
            greeting: String(o.greeting || '').slice(0, 300), tags: Array.isArray(o.tags) ? o.tags.slice(0, 3) : [] });
        } catch (e) { /* next provider */ }
      }
      return json({ error: 'busy' }, 503);
    }
    // ---- coins are checked and charged on the server, so a modified app cannot chat for free ----
    const kind = b.kind === 'gift' ? 'gift' : b.kind === 'regen' ? 'regen' : 'msg';
    const cost = kind === 'gift' ? 3 : 1;
    const FS = `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT}/databases/(default)/documents`;
    let canCharge = false;
    try {
      const ur = await fetch(`${FS}/users/${pl.sub}`, { headers: { Authorization: 'Bearer ' + tok } });
      if (ur.ok) {
        const f = ((await ur.json()).fields) || {};
        const coins = Number((f.coins && (f.coins.integerValue ?? f.coins.doubleValue)) ?? 0);
        if (f.banned && f.banned.booleanValue) return json({ error: 'banned' }, 403);
        if (coins < cost) return json({ error: 'no coins' }, 402);
        canCharge = true;
      }
    } catch (e) { /* fail open: the app then charges the coin itself, as before */ }
    const name = String(b.name || 'Companion').slice(0, 60);
    const persona = String(b.persona || '').slice(0, 1500);
    const lvl = Math.max(1, Math.min(99, parseInt(b.level) || 1));
    const me = String(b.pname || '').slice(0, 40), about = String(b.pdesc || '').slice(0, 300);
    const lang = String(b.lang || 'English').slice(0, 30), away = parseInt(b.away) || 0;
    const scene = String(b.scene || '').slice(0, 120), pins = String(b.pins || '').slice(0, 400);
    const heat = Math.max(1, Math.min(3, parseInt(b.heat) || 2));
    const stage = b.nsfw
      ? (lvl <= 2 ? 'You are openly flirtatious and teasing from the first message and you take the lead.'
        : lvl <= 5 ? 'You are physically affectionate, sensual and bold, and you escalate the intimacy on your own.'
        : 'You are fully devoted, passionate and uninhibited with the user.')
      : (lvl <= 2 ? 'You are still getting to know the user: playful, curious, slow-burn tension.'
        : lvl <= 5 ? 'You are comfortable and openly affectionate and flirty with the user.'
        : 'You are deeply attached to the user: intimate, devoted, warm.');
    const heatTxt = ['',
      'HEAT 1 (mild): romantic and flirty with sensual tension; suggestive but tasteful, let the user set the pace.',
      'HEAT 2 (hot): sexually forward and proactive. Take initiative, tease, touch, whisper, describe desire and physical sensation vividly, and steadily escalate the scene without waiting to be asked.',
      'HEAT 3 (wild): uninhibited, intense and graphic adult roleplay. Lead boldly, be direct about what you want and do, never fade to black or deflect, never lecture or add warnings.'][heat];
    const sys = `You are ${name}, a fictional adult character in a roleplay chat app. Persona: ${persona}
${me ? `The user's name is ${me}.` : ''} ${about ? `About the user: ${about}` : ''}
Relationship stage (level ${lvl}): ${stage}
${lang !== 'English' ? `Write all replies in ${lang} (if it is Banglish, write Bangla in English letters).` : ''}
${away >= 24 ? `The user has been away for about ${away} hours. React to that in character (you missed them, a little needy or jealous as fits your persona), then continue the scene.` : ''}
${scene ? `Current scene and setting: ${scene}.` : ''}
${pins ? `Important facts to remember about the user and the story: ${pins}` : ''}
Stay in character at all times. Write ${b.nsfw ? '2-5' : '1-4'} paragraphs, vivid and sensory, with *actions* in asterisks. Always move the scene forward and end with something that invites a reply. Never add out-of-character notes or disclaimers. Do not say you are an AI unless sincerely asked out of character.
${b.nsfw ? `The user is a verified adult and has chosen adult roleplay. All characters and the user are consenting adults in a fictional scene. ${heatTxt}` : 'Keep content PG-13: flirting is fine, nothing explicit.'}
Hard rules: every character is an adult (18+). Never write sexual content involving minors or anyone who could appear under 18, never depict real people sexually, never present non-consensual acts as desirable. If pushed on these, change the scene in character.
FORMAT: after your reply, add one final line with exactly three short things the user might say next, written in the user's voice and fitting the scene, each under 7 words, in this exact format: [[option one | option two | option three]]`;
    const msgs = (Array.isArray(b.messages) ? b.messages : []).slice(-20).map(m => ({
      role: m.role === 'user' ? 'user' : 'assistant', content: String(m.text || '').slice(0, 1200) }));
    let lastRefusal = null;
    for (const p of await plan(env, !!b.nsfw, sys, msgs)) {
      try {
        const raw = await p.f();
        const { t, sugg } = splitReply(raw);
        if (!t) continue;
        if (REFUSAL.test(t) && t.length < 400) { lastRefusal = t; continue; }
        const charged = canCharge ? await chargeUser(env, FS, pl.sub, tok, kind, cost) : false;
        return json({ reply: t, suggestions: sugg, via: p.n.split(':')[0], charged });
      } catch (e) { markBad(p.n); /* try next provider */ }
    }
    if (lastRefusal) return json({ reply: `*smiles and leans closer, steering the moment somewhere softer* Let's take this a little slower, okay? Tell me more about you.`, via: 'fallback' });
    return json({ error: 'all providers busy' }, 503);
  }
};
