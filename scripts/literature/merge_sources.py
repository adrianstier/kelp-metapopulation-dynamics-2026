"""Merge read-only source snapshots into the project library; preserve provenance."""
import json,re,hashlib,shutil,sqlite3,unicodedata
from pathlib import Path
import pymupdf
BASE=Path('literature'); rows=json.loads((BASE/'index/working_records.json').read_text())
def norm(s):return re.sub('[^a-z0-9]','',unicodedata.normalize('NFKD',s.lower()).encode('ascii','ignore').decode())
def ingest(r,source):
 raw=Path(source).read_bytes()
 if not raw.startswith(b'%PDF-'):raise ValueError(source)
 dest=BASE/'pdfs'/f"{r['paper_id']}.pdf";shutil.copy2(source,dest)
 with pymupdf.open(source) as doc: pages=[p.get_text(sort=True) for p in doc]
 tp=BASE/'text'/f"{r['paper_id']}.txt";tp.write_text('\n\n'.join(f'=== PDF PAGE {i+1} ===\n{p}' for i,p in enumerate(pages)))
 r.update(source_pdf=str(source),pdf_path=str(dest),text_path=str(tp),sha256=hashlib.sha256(raw).hexdigest(),pages=len(pages),status='copied_needs_identity_review',text_characters=sum(map(len,pages)))
 return r
# Explicitly correct mislabeled versions and incomplete local catalog titles.
byid={r['paper_id']:r for r in rows}
fix={
'p006700':'Modeling grazer-mediated effects of demographic and material connectivity on giant kelp metapopulation dynamics',
'p007003':'Spatial Portfolios in Coral Metapopulations Are Shaped by Spatiotemporal Asynchrony in Environmental Conditions',
'p008371':'Sea urchin mass mortality rapidly restores kelp forest communities',
'p008382':'Effects of heat waves and light deprivation on giant kelp juveniles (Macrocystis pyrifera, Laminariales, Phaeophyceae)',
'p008394':'Loss of Giant Kelp, Macrocystis pyrifera, Driven by Marine Heatwaves and Exacerbated by Poor Water Clarity in New Zealand',
'p008426':'Decreasing resilience of kelp beds along a latitudinal temperature gradient: potential implications for a warmer future',
'p008460':'Extreme marine heatwaves drive divergent kelp forest trajectories and alternative stable states',
'p008478':'Marine heatwave and keystone predator loss drive broad-scale decline and hinder recovery of a rocky intertidal kelp'}
for k,v in fix.items():byid[k].update(title=v,metadata_correction='Title transcribed from PDF first page')
byid['p008382']['doi']='10.1111/jpy.13000'
for k,y in [('p003782',2002),('p003783',2001)]:byid[k].update(year=y,authors='Ware, D. M.; Schweigert, J.',first_author='Ware',item_type='report',container='Canadian Science Advisory Secretariat Research Document',metadata_correction='PDF cover; preliminary technical report, not a journal article')
# These records describe the same work under a filename or an incorrect data DOI.
for old,canonical in [('p008313','p003625'),('p006747','p004561'),('p008346','p004702'),('p008457','p002210'),('p008409','p005051')]:
 a,b=byid[old],byid[canonical]
 b.setdefault('alternate_sources',[]).append(a)
 if not b.get('pdf_path'):ingest(b,a['source_pdf'])
 a.update(status='duplicate_record',canonical_id=canonical)
byid['p008399'].update(status='excluded',exclusion_reason='Actual PDF is Shannen Smith 2022 doctoral thesis Novel interactions in tropicalised ecosystems; catalog title/year misleading. Peripheral thesis, journal counterparts retained.')
# Main article and supporting information are distinct artifacts.
r=byid['p004783'];r['supplement_path']=r.pop('pdf_path');r['supplement_text_path']=r.pop('text_path');r['status']='main_article_missing_supplement_available'
# Neighboring repository's independently verified citation metadata and recovered PDFs.
root=Path('/Users/adrianstier/Documents/ChatGPT/sbc-el-nino-2026')
extra=json.loads((root/'literature/index/library.json').read_text())
selected={'R9085b4e7','Ra09378d6','R4532a0e4','Ra856bf2d','R0cfdacda','R5aae0b88','R8e6e5eed','Ree0e6318','Ra0e4ce63','R8e61b5a1','R5966dac2','R4df112ab','R2d39c013','R6b826f3a','Re507bd2c','R1005e875','R80106444','Rc9b88c06','Rb02422bc','Rb3dcf329','R85fd85be','Rf03cfcec','Rde016e28','Rf7cb1d21','Rede30551','Rb6465727','R00170dec','Rf550f333','Re77072e2','R80e4c00b'}
for e in extra:
 doi=(e.get('doi') or '').lower();matches=[r for r in rows if doi and doi==(r.get('doi') or '').lower() and r['status'] not in ['duplicate_record','excluded']]
 if not matches and e['id'] not in selected:continue
 r=matches[0] if matches else dict(paper_id=e['id'],files=[],zotero_links=[])
 r.setdefault('metadata_sources',[]).append(str(root/'literature/index/library.json'))
 for key,src in [('title','title'),('doi','doi'),('authors','authors'),('year','year'),('container','journal'),('abstract','abstract')]:r[key]=e.get(src) or r.get(key,'')
 r['first_author']=r['authors'].split(',')[0].split(';')[0];r.setdefault('item_type','journalArticle')
 if e.get('pdf_path'):
  path=root/e['pdf_path'];r.setdefault('files',[]).append(dict(path=str(path),origin='repo',repo=str(root)))
  if path.exists() and not r.get('pdf_path'):ingest(r,path)
 if not matches:rows.append(r)
# Specific critical local papers missed by title-only catalog discovery.
db=sqlite3.connect('file:/Users/adrianstier/literature-db/literature.sqlite?mode=ro',uri=True);db.row_factory=sqlite3.Row
for pid in ['p008343','p004191','p005086','p003838']:
 r=dict(db.execute('select * from papers where paper_id=?',(pid,)).fetchone());r['files']=[dict(x) for x in db.execute('select * from files where paper_id=?',(pid,))];r['zotero_links']=[dict(x) for x in db.execute('select * from zotero_links where paper_id=?',(pid,))];ingest(r,r['store_path']);rows.append(r)
(BASE/'index/merged_records.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False))
print('Records',len(rows),'main PDFs',sum(bool(r.get('pdf_path')) and r['status'] not in ['duplicate_record','excluded'] for r in rows))
