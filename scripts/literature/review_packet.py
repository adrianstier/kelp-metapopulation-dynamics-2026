"""Display page-anchored passages for annotation; extraction never marks a paper read."""
import json,re,sys
from pathlib import Path
rows=json.load(open('literature/index/merged_records.json'));rows=[r for r in rows if r.get('text_path') and r['status'] not in ['excluded','duplicate_record']]
ids=sys.argv[1:]
if len(ids)==2 and ids[0].isdigit():rows=rows[int(ids[0]):int(ids[1])]
else:rows=[r for r in rows if r['paper_id'] in ids]
for r in rows:
 text=Path(r['text_path']).read_text();pages=re.split(r'=== PDF PAGE (\d+) ===',text);blocks=[(int(pages[i]),pages[i+1]) for i in range(1,len(pages),2)]
 print('\n###',r['paper_id'],r['title'],'\nMETADATA ABSTRACT:','')
 print('OPENING:',re.sub(r'\s+',' ',text[:2300]))
 for name,pat in [('METHODS',r'(?im)^\s*(?:\d[. ]+)?(?:Materials and methods|Methods|Methodology|Study design)\s*$'),('RESULTS',r'(?im)^\s*(?:\d[. ]+)?Results(?: and discussion)?\s*$'),('DISCUSSION',r'(?im)^\s*(?:\d[. ]+)?Discussion(?: and conclusions)?\s*$')]:
  m=re.search(pat,text)
  if not m:
   names={'METHODS':['methods','materialsandmethods','materialandmethods','methodsandresults'],'RESULTS':['results','resultsanddiscussion'],'DISCUSSION':['discussion','discussionandconclusions']}[name]
   for line in re.finditer(r'^.*$',text,re.M):
    if re.sub('[^a-z]','',line.group().lower()) in names:m=line;break
  if m:
   prior=re.findall(r'=== PDF PAGE (\d+) ===',text[:m.start()]);print(name,'PDF page',prior[-1] if prior else '?',re.sub(r'\s+',' ',text[m.start():m.start()+900]))
  else:print(name,'heading not detected; inspect separately')
