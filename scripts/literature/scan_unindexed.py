"""Read-only first-page screening of repo PDFs absent from the central catalog."""
import json,sqlite3,re,concurrent.futures
from pathlib import Path
import pymupdf
out=Path('literature/index')
c=sqlite3.connect('file:/Users/adrianstier/literature-db/literature.sqlite?mode=ro',uri=True)
known={str(Path(r[0]).resolve()) for r in c.execute('select path from files')}
paths=sorted({str(Path(p).resolve()) for r in json.loads((out/'local_repository_inventory.json').read_text()) for p in r['pdf_paths'] if '/kelp-metapopulation-dynamics-2026/' not in p}-known)
pat=re.compile(r'kelp|macrocystis|nereocystis|metapopulation|spatial synchron|state.space|hidden markov|occupancy model|ecological forecast',re.I)
def scan(p):
 try:
  with pymupdf.open(p) as doc:
   text='\n'.join(doc[i].get_text() for i in range(min(2,len(doc))))
   return {'path':p,'pages':len(doc),'first_pages':text,'candidate':bool(pat.search(text[:6500])),'status':'readable' if len(text)>100 else 'needs_ocr'}
 except Exception as e:return {'path':p,'status':type(e).__name__,'candidate':False}
if __name__=='__main__':
 with concurrent.futures.ProcessPoolExecutor(max_workers=4) as pool:rows=list(pool.map(scan,paths))
 (out/'unindexed_repo_pdf_scan.json').write_text(json.dumps(rows,ensure_ascii=False))
 print('New paths screened',len(rows),'keyword candidates',sum(r['candidate'] for r in rows),flush=True)
 for i,r in enumerate(rows):
  if r['candidate']:print(i,Path(r['path']).name, '|',r.get('first_pages','')[:180].replace('\n',' '))
