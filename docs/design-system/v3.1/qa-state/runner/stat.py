import json,glob,collections,sys
R={}
for f in glob.glob('results/*.jsonl'):
    tag=f.split('/')[1].rsplit('.',2)[0]
    for l in open(f): r=json.loads(l); R.setdefault(tag,{})[r['k']]=r
for t,v in sorted(R.items()):
    c=collections.Counter(r['st'] for r in v.values()); print(t,len(v),dict(c),'last',max(r['at'] for r in v.values()))
    if len(sys.argv)>1:
        for k,n in collections.Counter((r['st'],r.get('r','')[:60]) for r in v.values() if r['st']!='PASS').most_common(14): print('   ',n,k)
