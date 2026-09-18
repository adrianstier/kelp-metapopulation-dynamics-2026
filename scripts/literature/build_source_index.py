"""Index discovery coverage without claiming full-text review of unselected sources."""
import csv
import json
import re
from pathlib import Path
from build_library import ROOT, BASE, INDEX, norm, read, csvwrite

records = read(INDEX / 'merged_records.json')
byid = {r['paper_id']: r for r in records}
bydoi = {str(r.get('doi') or '').lower(): r for r in records if r.get('doi')}
bytitle = {norm(r['title']): r for r in records}
bypath = {}
for r in records:
    for p in [r.get('source_pdf'), r.get('store_path')] + [f.get('path') for f in r.get('files', [])]:
        if p:
            bypath[p] = r

screen = []
def add(source, identifier, title, doi='', match=None, detail=''):
    screen.append(dict(source=source, source_id=identifier, title=title, doi=doi,
                       paper_id=match['paper_id'] if match else '',
                       disposition=match['status'] if match else 'not_selected_for_active_library',
                       detail=detail if match else 'Not matched to the scoped active library; no full-text review claimed. May include duplicates, datasets, peripheral works or unscreened aliases.'))

for r in read(INDEX / 'catalog_candidates.json'):
    add('central_catalog_candidate', r['paper_id'], r['title'], r.get('doi'), byid.get(r['paper_id']))

datasets = []
for item in read(INDEX / 'zotero_api_items.json'):
    d = item['data']
    title = re.sub('<[^>]+>', '', d.get('title', ''))
    doi = re.sub(r'^https?://(?:dx\.)?doi.org/', '', d.get('DOI', ''), flags=re.I).lower()
    match = bydoi.get(doi) or bytitle.get(norm(title))
    lib = item['library']
    identifier = f"{lib['type']}/{lib['id']}/{item['key']}"
    add('zotero_api', identifier, title, doi, match)
    if d.get('itemType') == 'dataset' or title.startswith('SBC LTER:'):
        datasets.append(dict(title=title, doi=doi, date=d.get('date'), zotero_source=identifier,
                             url=item.get('links', {}).get('alternate', {}).get('href', ''),
                             status='Metadata-only discovery record; dataset contents not reviewed in this literature task'))

for folder in read(INDEX / 'local_repository_inventory.json'):
    for p in folder['pdf_paths']:
        add('local_pdf_inventory', p, Path(p).name, match=bypath.get(p))

csvwrite(INDEX / 'source_screening.csv', screen, ['source', 'source_id', 'title', 'doi', 'paper_id', 'disposition', 'detail'])
csvwrite(INDEX / 'dataset_discovery.csv', datasets, ['title', 'doi', 'date', 'zotero_source', 'url', 'status'])
print(f'{len(screen)} source records indexed; {len(datasets)} dataset metadata records (duplicates retained by library).')
