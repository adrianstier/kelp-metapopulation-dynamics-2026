"""Read-only search of all accessible Zotero libraries; no credentials in outputs."""
import os,json,time,urllib.request,urllib.parse,urllib.error
from pathlib import Path
OUT=Path('literature/index');OUT.mkdir(parents=True,exist_ok=True)
KEY=os.environ['ZOTERO_API_KEY'];UID=os.environ['ZOTERO_LIBRARY_ID']
headers={'Zotero-API-Key':KEY,'Zotero-API-Version':'3','User-Agent':'KelpProjectLiteratureAudit/1.0'}
log=[]
def get(url):
 for attempt in range(5):
  try:
   with urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=35) as r:
    data=json.load(r);backoff=float(r.headers.get('Backoff','0'))
   if backoff:time.sleep(backoff)
   return data
  except urllib.error.HTTPError as e:
   if e.code==429 or e.code>=500:time.sleep(float(e.headers.get('Retry-After',str(2**attempt))));continue
   raise
 raise RuntimeError('Retry limit')
groups=get(f'https://api.zotero.org/users/{UID}/groups?limit=100')
libs=[('My Library',f'users/{UID}')]+[(g['data']['name'],f"groups/{g['id']}") for g in groups]
queries=['kelp','Macrocystis','metapopulation','synchrony','state-space','occupancy']
items={};cache=OUT/'zotero_search_cache';cache.mkdir(exist_ok=True)
for i,(name,lib) in enumerate(libs):
 for q in queries:
  dest=cache/(lib.replace('/','_')+'_'+q+'.json')
  try:
   if dest.exists():records=json.loads(dest.read_text())
   else:
    records=[];start=0
    while True:
     params=urllib.parse.urlencode({'q':q,'qmode':'titleCreatorYear','limit':100,'start':start,'format':'json'})
     batch=get(f'https://api.zotero.org/{lib}/items/top?{params}')
     records+=batch
     if len(batch)<100:break
     start+=100;time.sleep(.15)
    dest.write_text(json.dumps(records,ensure_ascii=False))
   for r in records:
    if r['data']['itemType'] not in ['attachment','note','annotation']:
     r['_search_library']=lib;r['_search_library_name']=name;items[lib+'/'+r['key']]=r
   log.append({'library':lib,'name':name,'query':q,'matches':len(records),'status':'ok'})
  except Exception as e:log.append({'library':lib,'name':name,'query':q,'status':'failed','error':type(e).__name__})
 (OUT/'zotero_api_items.json').write_text(json.dumps(list(items.values()),ensure_ascii=False,indent=2))
 (OUT/'zotero_api_search_log.json').write_text(json.dumps(log,indent=2))
 print(f'{i+1}/{len(libs)} libraries searched; {len(items)} unique library items',flush=True)
 time.sleep(.15)
