import json, sys, urllib.request, os, re
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
def get(u):
    try:
        r = urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'}), timeout=60)
        return r.status, r.read()
    except Exception as e:
        return str(e), b''
log = []
for page in ['https://www.hisnmuslim.com/', 'https://www.hisnmuslim.com/api', 'https://www.hisnmuslim.com/api/', 'https://www.hisnmuslim.com/api/api.html']:
    s, b = get(page)
    log.append(f'{page} -> {s} {len(b)}')
    if b:
        t = b.decode('utf-8', 'ignore')
        open(os.path.join(out, 'page_' + re.sub(r'\W', '_', page) + '.html'), 'w').write(t)
        for m in sorted(set(re.findall(r'["\'(]([^"\'()\s]*(?:api|json)[^"\'()\s]*)', t)))[:80]:
            log.append('   ref: ' + m)
codes = ['ms','my','malay','may','id','in','ind','indonesian','indonesia','bahasa','bm','ml','Malay','Indonesian','ms-MY','id-ID','en','ar']
for c in codes:
    for pat in ['https://www.hisnmuslim.com/api/{c}/27.json','https://www.hisnmuslim.com/api/{c}/husn_{c}.json']:
        u = pat.format(c=c); s, b = get(u)
        log.append(f'{u} -> {s} {len(b)}')
        if b: open(os.path.join(out, u.split('/api/')[1].replace('/', '_')), 'wb').write(b)
open(os.path.join(out, 'LOG.txt'), 'w').write('\n'.join(log))
print('\n'.join(log))
