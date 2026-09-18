"""Build the project bibliography from curated records and authored reading notes.

Run from any directory. Standard library only; no network or source-library writes.
PDF copies are renamed once, within this repository, with stable IDs retained.
"""
import csv
import hashlib
import json
import os
import re
import unicodedata
from collections import Counter
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / 'literature'
INDEX = BASE / 'index'
DATE = '2026-09-17'
PRIORITY = {
    'Ree0e6318': 'What canopy does and does not measure',
    'p003621': 'Landsat observation provenance',
    'p005383': 'Canopy coverage and missing observations',
    'p006706': 'Recruitment cohorts and delayed recovery',
    'p005060': 'Frond senescence and biomass memory',
    'p005061': 'Natural colonization and establishment',
    'p008343': 'Spore supply versus habitat availability',
    'p002215': 'Empirical connectivity and patch dynamics',
    'p008301': 'Source fecundity and directional transport in the 469-patch system',
    'Wanner2024': 'Dispersal versus shared environmental forcing',
    'p006700': 'Spore connectivity versus drift subsidy',
    'p004189': 'Shared environmental drivers of synchrony',
    'p004191': 'Nutrients and local senescence',
    'p004774': 'Bottom-water nutrient exposure',
    'p001107': 'The herring population-portfolio precedent',
    'p004748': 'State-space identifiability and validation',
    'p005058': 'Partial coupling of occurrence and abundance',
    'local_Dayton1984': 'Definitions of patch persistence and recovery',
}
TOPICS = {
    'Observation, biomass and data sources': r'canopy|remote sens|satellite|landsat|imagery|monitoring data|standing crop|primary production|pigment|physiological condition',
    'Demography, recruitment and establishment': r'recruit|coloniz|cohort|demograph|gametoph|sporophy|spore|senesc|shading|juvenile|life.history',
    'Connectivity, synchrony and portfolios': r'metapop|connectiv|dispers|synchron|portfolio|seascape|genetic|genotyp',
    'Physical forcing, nutrients and climate': r'wave|storm|climat|temperature|thermal|nutrient|nitrogen|warming|niño|nino|enso|oceanograph|disturbance',
    'Grazing, community feedbacks and recovery': r'urchin|graz|trophic|predator|herbiv|community|communities|turf|stable state|recovery|succession',
    'Statistical methods and forecasting': r'state.space|markov|forecast|bayesian|s.map|model evaluation|causal|occupancy and abundance',
    'Conservation and restoration': r'restor|conserv|protect|management|resilien|refugia',
}


def read(path):
    return json.loads(path.read_text())


def dump(path, obj):
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + '\n')


def slug(value):
    value = unicodedata.normalize('NFKD', str(value)).encode('ascii', 'ignore').decode()
    return re.sub(r'[^A-Za-z0-9]+', '_', value).strip('_')


def norm(value):
    return slug(value).replace('_', '').lower()


def rel(path, parent=BASE):
    return Path(os.path.relpath(ROOT / path, parent)).as_posix()


def csvwrite(path, rows, fields):
    with path.open('w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=fields, extrasaction='ignore', lineterminator='\n')
        w.writeheader()
        for row in rows:
            w.writerow({k: '; '.join(v) if isinstance(v, list) else v for k, v in row.items() if k in fields})


def citation(r):
    text = f"{r.get('authors') or r.get('first_author', 'Unknown author')} ({r.get('year', 'n.d.')}). {r['title']}."
    if r.get('container'):
        text += f" *{r['container']}*."
    if r.get('doi'):
        text += f" [DOI](https://doi.org/{quote(r['doi'], safe='/;():[]')})."
    return text


def move_copy(r, field, dest):
    if not r.get(field):
        return
    src = ROOT / r[field]
    if src != dest:
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists():
            raise RuntimeError(f'Refusing to overwrite existing artifact: {dest}')
        src.rename(dest)
    r[field] = dest.relative_to(ROOT).as_posix()


def bibescape(s):
    return str(s).replace('\\', r'\textbackslash{}').replace('&', r'\&').replace('%', r'\%').replace('#', r'\#').replace('_', r'\_')


def main():
    records = read(INDEX / 'merged_records.json')
    notes = read(INDEX / 'annotations.json')
    included, gaps, archives = [], [], []
    for r in records:
        pid = r['paper_id']
        if r['status'] in ['excluded', 'duplicate_record']:
            for field in ['pdf_path', 'text_path']:
                if r.get(field):
                    move_copy(r, field, BASE / 'archive' / r['status'] / Path(r[field]).name)
            archives.append(r)
            continue
        r['topics'] = [name for name, pattern in TOPICS.items() if re.search(pattern, r['title'], re.I)] or ['General ecology background']
        r['priority'] = 'Core' if pid in PRIORITY else 'Supporting'
        if not r.get('pdf_path'):
            r['read_status'] = 'Not read: no verified main PDF'
            gaps.append(r)
            continue
        if pid not in notes:
            raise ValueError(f'No authored annotation for {pid}')
        name = f"{slug(r.get('first_author') or 'Unknown')}_{r.get('year', 'nd')}_{slug(r['title'])[:85]}__{pid}.pdf"
        move_copy(r, 'pdf_path', BASE / 'pdfs' / name)
        if r.get('supplement_path'):
            move_copy(r, 'supplement_path', BASE / 'pdfs' / name.replace('.pdf', '__supplement.pdf'))
            r['supplement_sha256'] = hashlib.sha256((ROOT / r['supplement_path']).read_bytes()).hexdigest()
        data = (ROOT / r['pdf_path']).read_bytes()
        actual = hashlib.sha256(data).hexdigest()
        if actual != r['sha256']:
            raise ValueError(f'Checksum changed for {pid}')
        text = (ROOT / r['text_path']).read_text()
        title = r['title'].replace('CHAPTER 10 - ', '')
        r['identity_review'] = 'Title located in extracted opening pages' if norm(title) in norm(text[:22000]) else 'Opening inspected; title affected by OCR, line numbers or running-title formatting'
        r['status'] = 'included_verified_main_pdf'
        r['read_status'] = notes[pid]['read_status']
        r['review_evidence'] = notes[pid]['evidence']
        r['review_date'] = DATE
        r['citation_key'] = pid
        r['note_path'] = f'literature/notes/{pid}.md'
        r['version_note'] = r.get('version_note', 'Version retained as supplied in source library; not independently updated to latest publisher version')
        if pid in ['p003782', 'p003783']:
            r['citation_condition'] = 'Cover says “Not to be cited without permission of authors”; retained as internal background.'
        included.append(r)

    included.sort(key=lambda r: (norm(r.get('first_author', '')), r.get('year') or 0, norm(r['title'])))
    for r in included:
        n = notes[r['paper_id']]
        content = f"# {r['title']}\n\n{citation(r)}\n\n"
        content += f"**ID:** `{r['paper_id']}` · **Priority:** {r['priority']} · **Topics:** {'; '.join(r['topics'])}\n\n"
        content += f"[PDF]({rel(r['pdf_path'], BASE / 'notes')}) · [Searchable text]({rel(r['text_path'], BASE / 'notes')})\n\n"
        if r.get('supplement_path'):
            content += f"[Supplement]({rel(r['supplement_path'], BASE / 'notes')}); {r.get('supplement_review', 'not independently annotated')}.\n\n"
        for key, label in [('summary', 'Finding'), ('limitation', 'Limit'), ('application', 'Use in this repository'), ('evidence', 'Reading coverage')]:
            content += f"**{label}.** {n[key]}\n\n"
        content += f"**Review status:** {n['read_status']} ({DATE}). Targeted review does not mean cover-to-cover review or verification of every numerical result.\n\n"
        content += f"**PDF version:** {r['version_note']}.\n\n**Source:** `{r.get('source_pdf', '')}`\n\n**SHA256:** `{r['sha256']}`\n"
        if r.get('metadata_correction'):
            content += f"\n**Metadata correction:** {r['metadata_correction']}\n"
        if r.get('citation_condition'):
            content += f"\n**Citation condition:** {r['citation_condition']}\n"
        (ROOT / r['note_path']).write_text(content)

    dump(INDEX / 'merged_records.json', records)
    public_fields = ['paper_id', 'title', 'authors', 'first_author', 'year', 'container', 'item_type', 'doi', 'priority', 'topics', 'pdf_path', 'text_path', 'note_path', 'status', 'sha256', 'pages', 'read_status', 'review_evidence', 'review_date', 'version_note', 'metadata_correction', 'citation_condition', 'volume', 'number', 'pages_citation', 'publisher', 'supplement_path', 'supplement_text_path', 'supplement_sha256', 'supplement_review', 'identity_review']
    dump(INDEX / 'library.json', [{k: r[k] for k in public_fields if k in r} for r in included])
    dump(INDEX / 'missing_records.json', gaps)
    fields = ['paper_id', 'first_author', 'authors', 'year', 'title', 'container', 'doi', 'priority', 'topics', 'pdf_path', 'text_path', 'note_path', 'read_status', 'review_evidence', 'source_pdf', 'sha256', 'pages', 'version_note', 'metadata_correction', 'citation_condition']
    csvwrite(INDEX / 'library.csv', included, fields)
    csvwrite(INDEX / 'identity_audit.csv', records, ['paper_id', 'title', 'doi', 'rejected_doi', 'status', 'identity_review', 'metadata_correction', 'pdf_path', 'quarantined_pdf_path', 'canonical_id', 'sha256'])
    csvwrite(INDEX / 'reading_status.csv', included + gaps, ['paper_id', 'title', 'read_status', 'review_evidence', 'review_date'])

    bib = ['% Curated project bibliography, 2026-09-17. IDs are stable citation keys.', '% Only verified main PDFs are included. Missing citations are in missing_records.json.']
    for r in included:
        kind = {'book': 'book', 'bookSection': 'incollection', 'report': 'techreport'}.get(r.get('item_type'), 'article')
        values = {'title': '{' + bibescape(r['title']) + '}', 'author': bibescape(' and '.join(r['authors'].split('; '))), 'year': r['year']}
        if r.get('container'):
            values['booktitle' if kind == 'incollection' else 'institution' if kind == 'techreport' else 'publisher' if kind == 'book' else 'journal'] = bibescape(r['container'])
        for field in ['volume', 'number', 'pages_citation', 'publisher']:
            if r.get(field):
                values['pages' if field == 'pages_citation' else field] = bibescape(r[field])
        if r.get('doi'):
            values['doi'] = r['doi']
        values['file'] = r['pdf_path']
        values['keywords'] = bibescape('; '.join(r['topics']))
        values['note'] = bibescape(r.get('citation_condition') or r['version_note'])
        bib.append('@' + kind + '{' + r['paper_id'] + ',\n' + ',\n'.join('  ' + k + ' = {' + str(v) + '}' for k, v in values.items()) + '\n}')
    (BASE / 'references.bib').write_text('\n\n'.join(bib) + '\n')

    toc = ['# Annotated bibliography', '', f'Updated {DATE}. {len(included)} verified main works, alphabetized by first author. Each entry links to the local PDF and a provenance-rich note.', '', 'Reading coverage is explicit. Most entries are targeted full-text reviews of opening material and selected methods, results or discussion passages; this is not a claim that every page, equation, figure or supplement was read. Missing main texts are listed separately in [Missing PDFs](MISSING_PDFS.md).', '', '[Library guide](LITERATURE.md) · [BibTeX](references.bib) · [CSV](index/library.csv) · [Model implications](MODEL_IMPLICATIONS.md)', '']
    for r in included:
        n = notes[r['paper_id']]
        toc += [f"## {r['first_author']} ({r['year']}) — {r['title']}", '', citation(r), '', f"`{r['paper_id']}` · {r['priority']} · [PDF]({rel(r['pdf_path'])}) · [Note and provenance](notes/{r['paper_id']}.md)", '', f"**Finding.** {n['summary']}", '', f"**Limit.** {n['limitation']}", '', f"**Repository use.** {n['application']}", '', f"**Coverage.** {n['evidence']} ({n['read_status']}).", '']
        if r.get('citation_condition'):
            toc += [f"**Citation condition:** {r['citation_condition']}", '']
    toc[2:2] = ['GitHub contains the authored notes and citation indexes. PDFs, extracted full texts, archives and raw discovery snapshots remain local; links to those files require the local collection. Rebuilding and integrity validation also require the local curated snapshots and PDFs, so these commands are not standalone fresh-clone workflows.', '']
    (BASE / 'ANNOTATED_BIBLIOGRAPHY.md').write_text('\n'.join(toc))

    guide = ['# Project literature library', '', f'Updated {DATE}: **{len(included)} verified main PDFs and authored annotations**, **{sum(bool(r.get("supplement_path")) for r in included)} separate supplement**, and **{len(gaps)} unresolved main-PDF gaps**.', '', 'The library covers giant-kelp canopy dynamics, demography and recovery, physical forcing, spore and drift connectivity, synchrony, population portfolios, and relevant state-space/forecasting methods. Non-kelp papers are retained as identified conceptual or methodological analogues. Unrelated papers from other repositories were screened rather than copied wholesale.', '', '- [Annotated bibliography](ANNOTATED_BIBLIOGRAPHY.md): findings, limitations, repository uses and reading coverage.', '- [Model implications and data priorities](MODEL_IMPLICATIONS.md): how the evidence changes the next analysis.', '- [Index CSV](index/library.csv), [JSON](index/library.json), and [BibTeX](references.bib): stable IDs and local file links.', '- [Missing PDFs](MISSING_PDFS.md): gaps, including corrected citations formerly paired with the wrong PDFs.', '- [Provenance and screening](PROVENANCE.md): source inventory, Zotero API search, identity corrections and review limits.', '- [Reading status](index/reading_status.csv) and [identity audit](index/identity_audit.csv).', '', '## Start here', '']
    byid = {r['paper_id']: r for r in included}
    for pid, reason in PRIORITY.items():
        r = byid[pid]
        guide.append(f"- [{r['first_author']} {r['year']}](notes/{pid}.md) — {reason}.")
    guide += ['', '## Browse by topic', '', 'Papers may appear in more than one topic. The alphabetical bibliography contains each work once.', '']
    for topic in list(TOPICS) + ['General ecology background']:
        group = [r for r in included if topic in r['topics']]
        if not group:
            continue
        guide += [f'### {topic} ({len(group)})', '']
        guide += [f"- [{r['first_author']} {r['year']} — {r['title']}](notes/{r['paper_id']}.md)" for r in group]
        guide.append('')
    guide += ['## Update and search', '', 'Run `python3 scripts/literature/build_library.py` from the repository (or by absolute path) to rebuild indexes and notes from the curated record snapshot and manually authored annotations. Run `python3 scripts/literature/validate_library.py` to check integrity. Rebuilding does not query Zotero or mark papers read.', '', 'Search all extracted text with `rg -i "recruitment|senescence" literature/text`, then use the PDF-page markers to inspect the original. OCR and multi-column extraction can corrupt numbers and equations; verify these in the PDF before using them.', '', 'The earlier acquisition scripts and raw snapshots document this collection pass. They are not a single safe refresh pipeline; do not rerun staging/merge scripts over curated records. Add new candidates to a separate staging snapshot, verify identity, author notes, and then rebuild.', '']
    guide[2:2] = ['GitHub contains the authored notes and citation indexes. PDFs, extracted full texts, archives and raw discovery snapshots remain local; links to those files require the local collection. Rebuilding and integrity validation also require the local curated snapshots and PDFs, so these commands are not standalone fresh-clone workflows.', '']
    (BASE / 'LITERATURE.md').write_text('\n'.join(guide))

    missing = ['# Missing or unverified main PDFs', '', f'As of {DATE}, these {len(gaps)} citations have no verified main PDF in the active library. They were not read or given findings-based annotations. A DOI, Zotero attachment record, or supplement is not evidence that the main text is available.', '']
    for r in gaps:
        missing += [f"## {r['paper_id']}: {r['title']}", '', citation(r), '', f"**Status:** {r['status']}.", '', r.get('metadata_correction', 'No usable main PDF recovered from the searched local sources and attachment records.'), '']
        if r.get('quarantined_pdf_path'):
            missing += [f"The unrelated supplied PDF is [quarantined]({rel(r['quarantined_pdf_path'])}); it must not be cited as this work.", '']
    missing += ['## Acquisition attempts', '', 'Lauzon-Guay/Scheibling: the live Zotero attachment download returned 404; the publisher PDF attempt returned 401. Vitense: the publisher PDF attempt returned 403. Request these through library access or authors if needed. No access-control bypass was attempted. The Foster–Schiel community profile and Schiel–Foster book were not present as verified local main texts. Gerard (1982) was restored as a missing citation after its catalog PDF was identified as Wheeler (1980).', '', 'See [attempt log](index/final_acquisition_attempts.json) and [Zotero attachment inventory](index/zotero_attachment_inventory.json).', '']
    (BASE / 'MISSING_PDFS.md').write_text('\n'.join(missing))
    counts = {'review_date': DATE, 'main_works': len(included), 'supplements': sum(bool(r.get('supplement_path')) for r in included), 'missing_main_pdfs': len(gaps), 'duplicate_records': sum(r['status'] == 'duplicate_record' for r in archives), 'excluded_records': sum(r['status'] == 'excluded' for r in archives), 'main_pdf_bytes': sum((ROOT / r['pdf_path']).stat().st_size for r in included)}
    dump(INDEX / 'build_summary.json', counts)
    print(json.dumps(counts, indent=2))


if __name__ == '__main__':
    main()
