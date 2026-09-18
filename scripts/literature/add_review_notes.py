"""Persist manually authored review notes (JSON on stdin); no automated read claims."""
import json,sys
from pathlib import Path
p=Path('literature/index/annotations.json');x=json.loads(p.read_text())
for k,v in json.load(sys.stdin).items():
 if isinstance(v,list):v=dict(zip(['summary','limitation','application','evidence'],v),read_status='Targeted full-text review')
 x[k]=v
p.write_text(json.dumps(x,indent=2,ensure_ascii=False))
