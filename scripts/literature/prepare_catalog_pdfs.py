import json,hashlib,re,shutil,unicodedata
from pathlib import Path
import pymupdf
out=Path('literature');records=json.loads((out/'index/catalog_selected.json').read_text());seen={};rows=[]
def norm(s):return re.sub('[^a-z0-9]','',unicodedata.normalize('NFKD',s.lower()).encode('ascii','ignore').decode())
for r in records:
 source=next((p for p in [r['store_path']]+[x['path'] for x in r['files']] if p and Path(p).is_file()),None)
 if not source:r.update(status='missing_pdf');rows.append(r);continue
 raw=Path(source).read_bytes();sha=hashlib.sha256(raw).hexdigest()
 if not raw.startswith(b'%PDF-'):r.update(status='invalid_pdf');rows.append(r);continue
 if sha in seen:r.update(status='duplicate_bytes',canonical_id=seen[sha],sha256=sha);rows.append(r);continue
 with pymupdf.open(source) as doc:
  pages=[p.get_text(sort=True) for p in doc];n=len(doc)
 text='\n\n'.join(f'=== PDF PAGE {i+1} ===\n{t}' for i,t in enumerate(pages))
 first=' '.join(pages[:2]);title=norm(r['title'] or '');match=bool(len(title)>25 and title in norm(first))
 doi=(r['doi'] or '').lower();doi_match=bool(doi and doi in first.lower())
 r.update(source_pdf=source,sha256=sha,pages=n,title_phrase_match=match,doi_first_pages_match=doi_match,
  status='copied_identity_verified' if (match or doi_match) else 'copied_needs_identity_review',
  text_characters=len(text),first_page_dois=re.findall(r'10\.\d{4,9}/[^\s<>"\)]+',first))
 dest=out/'pdfs'/f"{r['paper_id']}.pdf";shutil.copy2(source,dest)
 (out/'text'/f"{r['paper_id']}.txt").write_text(text)
 r['pdf_path']=str(dest);r['text_path']=str(out/'text'/f"{r['paper_id']}.txt");seen[sha]=r['paper_id'];rows.append(r)
(out/'index/working_records.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False))
for r in rows:
 if r['status']!='copied_identity_verified':print(r['paper_id'],r['status'],r['title'],r.get('first_page_dois'))
print('Unique PDFs',len(seen),'verified',sum(r['status']=='copied_identity_verified' for r in rows))
