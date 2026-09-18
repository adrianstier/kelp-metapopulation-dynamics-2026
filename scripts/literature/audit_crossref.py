"""Cache read-only Crossref metadata with rate-limit backoff; no citation mutations."""
import json,time,requests
from pathlib import Path
root=Path('literature/index');cache=root/'crossref_cache';cache.mkdir(exist_ok=True)
rows=json.loads((root/'merged_records.json').read_text())
s=requests.Session();s.headers['User-Agent']='KelpProjectLiteratureAudit/1.0 (local research bibliography)'
for r in rows:
 if not r.get('doi') or r['status'] in ['duplicate_record','excluded']:continue
 p=cache/(r['paper_id']+'.json')
 if p.exists() and json.loads(p.read_text()).get('status')==200:continue
 try:
  for attempt in range(3):
   resp=s.get('https://api.crossref.org/works/'+r['doi'],timeout=20)
   if resp.status_code!=429:break
   time.sleep(min(60,float(resp.headers.get('Retry-After','30'))))
  p.write_text(json.dumps({'doi':r['doi'],'status':resp.status_code,'message':resp.json().get('message') if resp.ok else None},ensure_ascii=False,indent=2))
  if resp.status_code==429:print('Rate limit persists; stopping with explicit gaps',flush=True);break
 except Exception as e:p.write_text(json.dumps({'doi':r['doi'],'error':str(e)}))
 time.sleep(1.1)
print('Crossref pass finished',flush=True)
