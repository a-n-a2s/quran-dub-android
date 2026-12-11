// خادم أكواد الدخول لنسخة الأصدقاء (Cloudflare Worker + KV).
// كل كود يرتبط بأول جهاز يستخدمه، ويُرفض على أي جهاز آخر.
//
// الإعداد في لوحة Cloudflare:
//   - KV namespace اسمه CODES مربوط بالـ Worker باسم المتغير: CODES
//   - متغير نصي (Variable) اسمه CODE_HASHES: تجزئات SHA-256 للأكواد السبعة
//     مفصولة بفواصل (الأكواد نفسها لا تُخزَّن هنا ولا في التطبيق).
const headers = { 'content-type': 'application/json', 'access-control-allow-origin': '*' };
const reply = (obj, status = 200) => new Response(JSON.stringify(obj), { status, headers });

async function sha256Hex(text) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') return reply({ ok: true });
    if (request.method !== 'POST') return reply({ ok: false, error: 'method' }, 405);
    let body;
    try {
      body = await request.json();
    } catch (_) {
      return reply({ ok: false, error: 'bad_request' }, 400);
    }
    const code = String(body.code || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
    const device = String(body.device || '');
    if (!code || code.length > 64 || !/^[A-Za-z0-9-]{16,64}$/.test(device)) {
      return reply({ ok: false, error: 'bad_request' }, 400);
    }
    const hash = await sha256Hex(code);
    const valid = String(env.CODE_HASHES || '')
      .split(',')
      .map((s) => s.trim().toLowerCase())
      .filter(Boolean)
      .includes(hash);
    if (!valid) return reply({ ok: false, error: 'invalid' }, 403);

    const owner = await env.CODES.get(hash);
    if (owner === null) {
      await env.CODES.put(hash, device);
      return reply({ ok: true });
    }
    if (owner === device) return reply({ ok: true });
    return reply({ ok: false, error: 'used' }, 409);
  },
};
