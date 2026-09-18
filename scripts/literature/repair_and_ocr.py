import json,subprocess,hashlib,shutil,tempfile
from pathlib import Path
import pymupdf
P=Path('literature/index/merged_records.json');rows=json.loads(P.read_text());r=next(r for r in rows if r['paper_id']=='p004783');source=Path('/Users/adrianstier/Zotero/storage/7GSTSPUZ/Liang_2024_HeatwaveBiodiversityStabilityKelp.pdf');dest=Path('literature/pdfs/p004783.pdf');shutil.copy2(source,dest);r.update(source_pdf=str(source),pdf_path=str(dest),text_path='literature/text/p004783.txt',sha256=hashlib.sha256(dest.read_bytes()).hexdigest(),status='copied_identity_verified',doi='10.1002/ecy.4288',authors='Liang, Maowei; Lamy, Thomas; Reuman, Daniel C.; Wang, Shaopeng; Bell, Tom W.; Cavanaugh, Kyle C.; Castorani, Max C. N.',metadata_correction='Main article recovered from Zotero attachment 7GSTSPUZ; prior PDF was Appendix S1 and prior author attribution was incorrect')
t=subprocess.run(['pdftotext',str(dest),'-'],capture_output=True).stdout.decode('utf8',errors='replace').rstrip('\f');pg=t.split('\f');r['pages']=len(pg);Path(r['text_path']).write_text('\n\n'.join(f'=== PDF PAGE {i+1} ===\n{s}' for i,s in enumerate(pg)))
for r in rows:
 if not r.get('text_path') or r['status'] in ['excluded','duplicate_record']:continue
 path=Path(r['text_path']);text=path.read_text()
 if len(text)/r['pages']>=1000:continue
 print('OCR',r['paper_id'],r['pages'],flush=True)
 with pymupdf.open(r['pdf_path']) as doc,tempfile.TemporaryDirectory() as td:
  texts=[]
  for i,p in enumerate(doc):
   img=Path(td)/f'p{i}.png';p.get_pixmap(matrix=pymupdf.Matrix(2.5,2.5)).save(img)
   res=subprocess.run(['tesseract',str(img),'stdout'],capture_output=True);texts.append(res.stdout.decode('utf8',errors='replace'))
 path.write_text('\n\n'.join(f'=== PDF PAGE {i+1} ===\n{s}' for i,s in enumerate(texts)));r['text_extraction']='Tesseract OCR, 180 dpi; verify numerical claims against page images'
P.write_text(json.dumps(rows,indent=2,ensure_ascii=False))
