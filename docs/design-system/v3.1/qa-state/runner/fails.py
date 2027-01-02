import json,glob
OUT='/home/user/zangar/docs/design-system/v3.1/qa-state/'
for app,p in [('client','127-102716'),('business','127-140442'),('pro','127-202323'),('control','127-245566')]:
    F={f['id']:f for f in json.load(open(f'data/{p}_R.json'))['frames']}
    res={}
    for f in glob.glob(f'results/{p}_R.*.jsonl'):
        for l in open(f):
            r=json.loads(l); res[r['k']]=r
    rows=[r for r in res.values() if r['st']=='FAIL']
    out=[f'# {app}: RU Light, неудачные нажатия ({len(rows)}), до разбора','','| Кадр | Имя кадра | Элемент | Что наблюдалось | Ожидалось | Скриншот (runner) |','|---|---|---|---|---|---|']
    for r in sorted(rows,key=lambda r:(r['r'],r['f'])):
        out.append(f"| {r['f']} | {F.get(r['f'],{}).get('n','')} | {r.get('l') or r['name']} | {r['r']} | {r.get('exp') or ''} | {r.get('shot','')} |")
    open(OUT+f'fails-{app}.md','w').write('\n'.join(out)+'\n'); print(app,len(rows))
