// Cloudflare Worker: verifies Firebase login token, hides the AI key, proxies to OpenRouter.
const JWK = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
let keys;
const b64u = s => { s = s.replace(/-/g, '+').replace(/_/g, '/'); while (s.length % 4) s += '='; return Uint8Array.from(atob(s), c => c.charCodeAt(0)); };
const dec = s => JSON.parse(new TextDecoder().decode(b64u(s)));
const json = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { 'Content-Type': 'application/json' } });

async function verify(tok, env) {
  const [h, p, s] = tok.split('.');
  const hd = dec(h), pl = dec(p);
  const now = Date.now() / 1000;
  if (pl.aud !== env.FIREBASE_PROJECT || pl.iss !== 'https://securetoken.google.com/' + env.FIREBASE_PROJECT || pl.exp < now || !pl.sub) throw new Error('claims');
  if (!keys) keys = (await (await fetch(JWK)).json()).keys;
  const jwk = keys.find(k => k.kid === hd.kid);
  if (!jwk) { keys = undefined; throw new Error('kid'); }
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64u(s), new TextEncoder().encode(h + '.' + p));
  if (!ok) throw new Error('sig');
  return pl;
}

export default {
  async fetch(req, env) {
    if (req.method !== 'POST') return new Response('ok');
    try { await verify((req.headers.get('Authorization') || '').replace('Bearer ', ''), env); }
    catch (e) { return json({ error: 'unauthorized' }, 401); }
    let b; try { b = await req.json(); } catch { return json({ error: 'bad' }, 400); }
    const name = String(b.name || 'Companion').slice(0, 60);
    const persona = String(b.persona || '').slice(0, 1500);
    const sys = `You are ${name}, a fictional character in a roleplay chat app. Persona: ${persona}
Stay in character. Reply in 1-4 short paragraphs. Be warm, playful and engaging. Do not say you are an AI unless the user sincerely asks out of character.
${b.nsfw ? 'The user is a verified adult. Mature romantic and sexual roleplay between consenting adult characters is allowed.' : 'Keep content PG-13. No explicit sexual content.'}
Hard rules: every character is an adult (18+). Never write sexual content involving minors or anyone who could appear under 18, never depict real people sexually, and never present non-consensual acts as desirable. If pushed, change the scene in character.`;
    const msgs = (Array.isArray(b.messages) ? b.messages : []).slice(-16).map(m => ({
      role: m.role === 'user' ? 'user' : 'assistant', content: String(m.text || '').slice(0, 1000) }));
    const r = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + env.OPENROUTER_KEY, 'Content-Type': 'application/json', 'HTTP-Referer': env.SITE, 'X-Title': 'Velvora' },
      body: JSON.stringify({ model: env.MODEL, messages: [{ role: 'system', content: sys }, ...msgs], max_tokens: 350, temperature: 0.9 })
    });
    if (!r.ok) return json({ error: 'upstream', status: r.status }, 502);
    const j = await r.json();
    const reply = j.choices && j.choices[0] && j.choices[0].message && j.choices[0].message.content;
    if (!reply) return json({ error: 'empty' }, 502);
    return json({ reply });
  }
};
