import json,os,re,hashlib,shutil,subprocess,urllib.request,urllib.error
from pathlib import Path
import pymupdf
P=Path('literature');rows=json.loads((P/'index/merged_records.json').read_text());attachments=json.loads((P/'index/zotero_attachment_inventory.json').read_text());log=[]
def add_pdf(r,path):
 raw=Path(path).read_bytes()
 if not raw.startswith(b'%PDF-'):raise ValueError('Not PDF')
 rawtext=subprocess.run(['pdftotext',str(path),'-'],capture_output=True).stdout.decode('utf8',errors='replace');pages=rawtext.split('\f');pages=pages[:-1] if not pages[-1].strip() else pages
 first=' '.join(pages[:3]);norm=lambda s:re.sub('[^a-z0-9]','',s.lower())
 if 'appendix s1 for' in first[:1000].lower():raise ValueError('Supplement, not main article')
 if not ((r.get('doi') and r['doi'].lower() in first.lower()) or norm(r['title']) in norm(first)):raise ValueError('Needs manual identity verification')
 dest=P/'pdfs'/f"{r['paper_id']}.pdf";shutil.copy2(path,dest) if Path(path).resolve()!=dest.resolve() else None
 tp=P/'text'/f"{r['paper_id']}.txt";tp.write_text('\n\n'.join(f'=== PDF PAGE {i+1} ===\n{p}' for i,p in enumerate(pages)))
 r.update(source_pdf=str(path),pdf_path=str(dest),text_path=str(tp),pages=len(pages),sha256=hashlib.sha256(raw).hexdigest(),status='copied_identity_verified')
# Supplement stays separately named, preventing overwrite during main-article recovery.
r=next(r for r in rows if r['paper_id']=='p004783')
for k in ['supplement_path','supplement_text_path']:
 if r.get(k):
  src=Path(r[k]);dest=src.with_stem(src.stem+'_supplement');shutil.move(src,dest);r[k]=str(dest)
# Recover main articles directly from existing Zotero attachment directories, then Web API.
for r in rows:
 if r.get('pdf_path') or r['status'] in ['excluded','duplicate_record']:continue
 for a in attachments:
  if a['paper_id']!=r['paper_id'] or a.get('data',{}).get('contentType')!='application/pdf':continue
  d=a['data'];local=Path('/Users/adrianstier/Zotero/storage')/a['key']/d.get('filename','')
  try:
   if local.is_file():add_pdf(r,local);log.append(dict(paper_id=r['paper_id'],route=str(local),status='copied'));break
   url=f"https://api.zotero.org/{a['library']}/items/{a['key']}/file"
   req=urllib.request.Request(url,headers={'Zotero-API-Key':os.environ['ZOTERO_API_KEY'],'Zotero-API-Version':'3'})
   with urllib.request.urlopen(req,timeout=30) as resp:raw=resp.read()
   tmp=Path('/tmp')/(a['key']+'.pdf');tmp.write_bytes(raw);add_pdf(r,tmp);r['source_url']=url;log.append(dict(paper_id=r['paper_id'],route=url,status='downloaded'));break
  except Exception as e:log.append(dict(paper_id=r['paper_id'],route=str(local),status=str(e)))
# New core classic identified by first-page inspection in the local repository sweep.
r=dict(paper_id='local_Dayton1984',title='Patch Dynamics and Stability of Some California Kelp Communities',authors='Dayton, Paul K.; Currie, Vickie; Gerrodette, Tim; Keller, Brian D.; Rosenthal, Rick; Ven Tresca, David',first_author='Dayton',year=1984,doi='10.2307/1942498',container='Ecological Monographs',item_type='journalArticle',files=[],zotero_links=[])
add_pdf(r,'/Users/adrianstier/kelp-cascade-dynamics/literature/pdfs/Dayton_1984_PatchDynamicsStabilityOfSomeCalifornia.pdf');rows.append(r)
# Citation chaining revealed a directly relevant paper absent from the searched catalogs.
r=dict(paper_id='Wanner2024',title='Dispersal synchronizes giant kelp forests',authors='Wanner, Miriam S.; Walter, Jonathan A.; Reuman, Daniel C.; Bell, Tom W.; Castorani, Max C. N.',first_author='Wanner',year=2024,doi='10.1002/ecy.4270',container='Ecology',item_type='journalArticle',files=[],zotero_links=[])
url='https://castorani.evsc.virginia.edu/wp-content/uploads/2024/02/Wanner-et-al_Ecology.pdf'
try:
 with urllib.request.urlopen(url,timeout=40) as resp:raw=resp.read()
 tmp=Path('/tmp/kelp_Wanner2024.pdf');tmp.write_bytes(raw);add_pdf(r,tmp);r['source_url']=url;rows.append(r);log.append(dict(paper_id=r['paper_id'],route=url,status='downloaded_author_repository'))
except Exception as e:r['status']='missing_pdf';rows.append(r);log.append(dict(paper_id=r['paper_id'],route=url,status=str(e)))
(P/'index/acquisition_log.json').write_text(json.dumps(log,indent=2));(P/'index/merged_records.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False))
print(json.dumps(log,indent=2));print('Main PDFs',sum(bool(r.get('pdf_path')) and r['status'] not in ['duplicate_record','excluded'] for r in rows))
