"""Validate artifact integrity and reading-note completeness, not scientific truth."""
import hashlib
import json
import re
from collections import Counter
from pathlib import Path
from urllib.parse import unquote
import pymupdf
from build_library import ROOT, BASE, INDEX, read, dump

rows = read(INDEX / 'library.json')
notes = read(INDEX / 'annotations.json')
errors = []
ids = [r['paper_id'] for r in rows]
if len(ids) != len(set(ids)):
    errors.append('Duplicate paper IDs')
for field in ['doi', 'sha256']:
    counts = Counter(str(r.get(field)).lower() for r in rows if r.get(field))
    errors += [f'Duplicate {field}: {value}' for value, n in counts.items() if n > 1]

for r in rows:
    pid = r['paper_id']
    for key in ['title', 'authors', 'year', 'pdf_path', 'text_path', 'note_path', 'read_status', 'review_evidence']:
        if not r.get(key):
            errors.append(f'{pid}: missing {key}')
    for field, checksum in [('pdf_path', 'sha256'), ('supplement_path', 'supplement_sha256')]:
        if not r.get(field):
            continue
        p = ROOT / r[field]
        if not p.is_file():
            errors.append(f'{pid}: missing {p}')
            continue
        raw = p.read_bytes()
        if hashlib.sha256(raw).hexdigest() != r[checksum]:
            errors.append(f'{pid}: checksum mismatch ({field})')
        try:
            with pymupdf.open(p) as doc:
                if doc.page_count < 1 or doc.needs_pass:
                    errors.append(f'{pid}: unusable PDF')
                if field == 'pdf_path' and doc.page_count != r['pages']:
                    errors.append(f'{pid}: page count mismatch')
        except Exception as e:
            errors.append(f'{pid}: PDF parse failure {e}')
    if pid not in notes or any(not notes[pid].get(k) for k in ['summary', 'limitation', 'application', 'evidence']):
        errors.append(f'{pid}: incomplete annotation')
    if not (ROOT / r['text_path']).read_text().startswith('=== PDF PAGE 1 ==='):
        errors.append(f'{pid}: missing text page markers')
    src = Path(r.get('source_pdf', ''))
    if src.is_file() and hashlib.sha256(src.read_bytes()).hexdigest() != r['sha256']:
        errors.append(f'{pid}: copy differs from original source')

# Check relative links in the user-facing library documents and notes.
checked_links = 0
for md in list(BASE.glob('*.md')) + list((BASE / 'notes').glob('*.md')):
    for target in re.findall(r'\]\(([^\s]+)\)', md.read_text()):
        if target.startswith(('https:', 'http:', '#', 'mailto:')):
            continue
        target = unquote(target.split('#')[0])
        if not (md.parent / target).exists() and (md.parent / target).resolve() != (INDEX / 'validation.json').resolve():
            errors.append(f'Broken link in {md.name}: {target}')
        checked_links += 1

bib = (BASE / 'references.bib').read_text()
bib_ids = re.findall(r'@\w+\{([^,]+),', bib)
if set(bib_ids) != set(ids) or len(bib_ids) != len(ids):
    errors.append('BibTeX IDs do not match active library')
if bib.count('{') != bib.count('}'):
    errors.append('Unbalanced BibTeX braces')

expected_pdfs = {ROOT / r['pdf_path'] for r in rows} | {ROOT / r['supplement_path'] for r in rows if r.get('supplement_path')}
extras = set((BASE / 'pdfs').glob('*.pdf')) - expected_pdfs
if extras:
    errors.append(f'Unindexed PDFs in active folder: {sorted(map(str, extras))}')

report = dict(status='passed' if not errors else 'failed', main_works=len(rows), active_pdf_files=len(expected_pdfs),
              authored_annotations=len(notes), relative_links_checked=checked_links,
              unique_main_checksums=len(set(r['sha256'] for r in rows)),
              pdf_integrity_and_page_counts='checked', original_local_copy_checksums='checked where local source still exists',
              scientific_review='Targeted passage review; validation does not establish complete reading or scientific correctness', errors=errors)
dump(INDEX / 'validation.json', report)
print(json.dumps(report, indent=2))
raise SystemExit(bool(errors))
