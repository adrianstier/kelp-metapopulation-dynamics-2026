"""Read-only Zotero attachment audit for selected records."""
import os,json,re,time,urllib.request,urllib.error
from pathlib import Path
P=Path('literature/index');rows=json.loads((P/'merged_records.json').read_text());items=json.loads((P/'zotero_api_items.json').read_text());out=[]
def norm(s):return re.sub('[^a-z0-9]','',s.lower())
for r in rows:
 if r['status'] in ['duplicate_record','excluded']:continue
 matches=[i for i in items if ((r.get('doi') and norm(r['doi'])==norm(i['data'].get('DOI',''))) or norm(r['title'])==norm(i['data']['title']))]
 r['live_zotero_matches']=[dict(library=i['_search_library'],key=i['key'],url=i['links']['alternate']['href']) for i in matches]
 for i in matches:
  if not i.get('meta',{}).get('numChildren'):continue
  lib=i['_search_library'];key=i['key'];cache=P/'zotero_attachment_cache'/f"{lib.replace('/','_')}_{key}.json";cache.parent.mkdir(exist_ok=True)
  if cache.exists():children=json.loads(cache.read_text())
  else:
   for attempt in range(4):
    try:
     req=urllib.request.Request(f'https://api.zotero.org/{lib}/items/{key}/children?format=json&limit=100',headers={'Zotero-API-Key':os.environ['ZOTERO_API_KEY'],'Zotero-API-Version':'3'})
     with urllib.request.urlopen(req,timeout=25) as resp:children=json.load(resp);backoff=int(resp.headers.get('Backoff','0'))
     cache.write_text(json.dumps(children,indent=2));time.sleep(backoff);break
    except urllib.error.HTTPError as e:
     if e.code==429 or e.code>=500:time.sleep(int(e.headers.get('Retry-After','3')));continue
     children=[];out.append(dict(paper_id=r['paper_id'],library=lib,key=key,error=str(e)));break
    except Exception as e:children=[];out.append(dict(paper_id=r['paper_id'],library=lib,key=key,error=str(e)));break
   else:children=[]
  for c in children:
   d=c['data']
   if d.get('itemType')=='attachment':out.append(dict(paper_id=r['paper_id'],library=lib,parent_key=key,key=c['key'],data=d,links=c.get('links',{})))
 print(r['paper_id'],len(matches),'records',flush=True)
 (P/'zotero_attachment_inventory.json').write_text(json.dumps(out,indent=2))
(P/'merged_records.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False))
