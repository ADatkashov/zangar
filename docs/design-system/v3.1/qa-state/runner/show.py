import json,sys,glob
for f in sys.argv[1:]:
    for l in open(f):
        r=json.loads(l); print(r['k'],r['l'][:14],r['a'][:36],r['st'],r.get('r',''),r.get('exp',''),r.get('got',''),r.get('first',''),r['ms'],r.get('ncc',''))
