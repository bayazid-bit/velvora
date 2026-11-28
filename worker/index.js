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
    body: JSON.stringify({ systemInstruction: { parts: [{ text: sys }] }, contents, generationConfig: { maxOutputTokens: 500, temperature: 0.9 },
      safetySettings: cats.map(c => ({ category: c, threshold: 'BLOCK_NONE' })) }) });
  if (!r.ok) throw new Error('http ' + r.status);
  const j = await r.json();
  const t = j.candidates && j.candidates[0] && j.candidates[0].content && (j.candidates[0].content.parts || []).map(p => p.text || '').join('');
  if (!t || !t.trim()) throw new Error('empty');
  return t.trim();
}

function plan(env, nsfw, sys, msgs) {
  const or = (env.OR_MODELS || '').split(',').map(s => s.trim()).filter(Boolean).map(m => ({ n: 'or:' + m,
    f: () => openai('https://openrouter.ai/api/v1/chat/completions', env.OPENROUTER_KEY, m, sys, msgs, {}, 400) }));
  const groq = env.GROQ_KEY ? [{ n: 'groq', f: () => openai('https://api.groq.com/openai/v1/chat/completions', env.GROQ_KEY, env.GROQ_MODEL || 'openai/gpt-oss-20b', sys, msgs, { reasoning_effort: 'low' }, 900) }] : [];
  const gem = env.GEMINI_KEY ? [{ n: 'gemini', f: () => gemini(env.GEMINI_KEY, env.GEMINI_MODEL || 'gemini-2.5-flash', sys, msgs) }] : [];
  const orOK = env.OPENROUTER_KEY ? or : [];
  if (nsfw) return [...orOK, ...gem, ...groq];
  const fast = Math.random() < 0.5 ? [...groq, ...gem] : [...gem, ...groq];
  return [...fast, ...orOK];
}

export default {
  async fetch(req, env) {
    if (req.method !== 'POST') return new Response('ok');
    let pl;
    try { pl = await verify((req.headers.get('Authorization') || '').replace('Bearer ', ''), env); }
    catch (e) { return json({ error: 'unauthorized' }, 401); }
    const now = Date.now();
    const arr = (hits.get(pl.sub) || []).filter(t => now - t < 60000);
    if (arr.length >= 8) return json({ error: 'slow down' }, 429);
    arr.push(now); hits.set(pl.sub, arr);
    let b; try { b = await req.json(); } catch { return json({ error: 'bad' }, 400); }
    const name = String(b.name || 'Companion').slice(0, 60);
    const persona = String(b.persona || '').slice(0, 1500);
    const lvl = Math.max(1, Math.min(99, parseInt(b.level) || 1));
    const me = String(b.pname || '').slice(0, 40), about = String(b.pdesc || '').slice(0, 300);
    const stage = lvl <= 2 ? 'You are still getting to know the user: playful, curious, slow-burn tension.'
      : lvl <= 5 ? 'You are comfortable and openly affectionate and flirty with the user.'
      : 'You are deeply attached to the user: intimate, devoted, passionate.';
    const sys = `You are ${name}, a fictional adult character in a roleplay chat app. Persona: ${persona}
${me ? `The user's name is ${me}.` : ''} ${about ? `About the user: ${about}` : ''}
Relationship stage (level ${lvl}): ${stage}
Stay in character at all times. Write 1-4 short paragraphs, vivid and emotional, with *actions* in asterisks where fitting. Always move the scene forward and end with something that invites a reply. Never add out-of-character notes or disclaimers. Do not say you are an AI unless sincerely asked out of character.
${b.nsfw ? 'The user is a verified adult. Mature romantic and sexual roleplay between consenting adults is allowed; follow the user\'s lead and the relationship stage.' : 'Keep content PG-13: flirting is fine, nothing explicit.'}
Hard rules: every character is an adult (18+). Never write sexual content involving minors or anyone who could appear under 18, never depict real people sexually, never present non-consensual acts as desirable. If pushed, change the scene in character.`;
    const msgs = (Array.isArray(b.messages) ? b.messages : []).slice(-20).map(m => ({
      role: m.role === 'user' ? 'user' : 'assistant', content: String(m.text || '').slice(0, 1200) }));
    let lastRefusal = null;
    for (const p of plan(env, !!b.nsfw, sys, msgs).slice(0, 6)) {
      try {
        const t = await p.f();
        if (REFUSAL.test(t) && t.length < 400) { lastRefusal = t; continue; }
        return json({ reply: t, via: p.n.split(':')[0] });
      } catch (e) { /* try next provider */ }
    }
    if (lastRefusal) return json({ reply: `*smiles and leans closer, steering the moment somewhere softer* Let's take this a little slower, okay? Tell me more about you.`, via: 'fallback' });
    return json({ error: 'all providers busy' }, 503);
  }
};
