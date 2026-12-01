import json, sys, urllib.request, os
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
def get(u):
    try:
        r = urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'}), timeout=60)
        return r.status, r.read()
    except Exception as e:
        return str(e), b''
log = []
for u in [
  'https://www.hisnmuslim.com/api/husn_languages.json',
  'https://www.hisnmuslim.com/api/languages.json',
  'https://www.hisnmuslim.com/api/ar/husn_ar.json',
  'https://www.hisnmuslim.com/api/en/husn_en.json',
  'https://www.hisnmuslim.com/api/id/husn_id.json',
  'https://www.hisnmuslim.com/api/ms/husn_ms.json',
  'https://www.hisnmuslim.com/api/ar/27.json',
  'https://www.hisnmuslim.com/api/en/27.json',
  'https://www.hisnmuslim.com/api/id/27.json',
  'https://www.hisnmuslim.com/api/ms/27.json',
]:
    s, b = get(u)
    log.append(f'{u} -> {s} {len(b)}')
    if b:
        open(os.path.join(out, u.split('/api/')[1].replace('/', '_')), 'wb').write(b)
open(os.path.join(out, 'LOG.txt'), 'w').write('\n'.join(log))
print('\n'.join(log))
