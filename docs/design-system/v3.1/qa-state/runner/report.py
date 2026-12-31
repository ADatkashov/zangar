# Rewrites the generated part of docs/design-system/v3.1/full-click.md from data/ and results/
import json,glob,collections,os,subprocess,datetime,re
DOC='/home/user/zangar/docs/design-system/v3.1/full-click.md'
APPS=[('Client','127-102716'),('Business','127-140442'),('Pro','127-202323'),('Control','127-245566')]
VARS=[('RU Light','R'),('RU Dark','D'),('KK Light','K'),('KK Dark','KD'),('EN Light','E'),('EN Dark','ED')]
plan=json.loads(subprocess.check_output(['node','-e',"const r=require('./run_all.js'),fs=require('fs');const o={};for(const f of fs.readdirSync('data')){const d=JSON.parse(fs.readFileSync('data/'+f));o[f.replace('.json','')]={t:r.tests(d),frames:d.frames.length,exported:d.exported}}console.log(JSON.stringify(o))"]))
res=collections.defaultdict(dict)
for f in glob.glob('results/*.jsonl'):
    tag=os.path.basename(f).rsplit('.',2)[0]
    for l in open(f):
        r=json.loads(l); res[tag][r['k']]=r
hm=lambda t:datetime.datetime.fromtimestamp(t,datetime.UTC).strftime('%H:%M')
rows=[];other=[];SC=json.load(open('results/script_variants.json'));tot=collections.Counter();fails=collections.defaultdict(list);skips=collections.Counter()
for app,pid in APPS:
    for vn,v in VARS:
        if v is None: rows.append(f'| {app} | {vn} | не выгружен | — | — | — | — | — | — |'); continue
        tags=[t for t in plan if t==f'{pid}_{v}' or (t.startswith(f'{pid}_{v}') and t[len(pid)+1+len(v):].lstrip('.').isdigit())]
        if not tags: rows.append(f'| {app} | {vn} | не выгружен | — | — | — | — | — | — |'); continue
        keys=[(t,k) for t in tags for k in plan[t]['t']]
        c=collections.Counter()
        for t,x in keys:
            r=res[t].get(x['k'])
            if r and (r.get('sfp')!=x.get('sfp') or r.get('dfp')!=x.get('dfp')): r=None
            if not r: c['RUN']+=1; continue
            c[r['st']]+=1
            if r['st']=='FAIL': fails[(app,r['r'])].append((vn,r))
            if r['st']=='NA' and v=='R': skips[r['r']]+=1
        if v!='R':
            s_=SC[f'{app} {vn}']
            other.append(f"| {app} | {vn} | проверено скриптом, не прокликано | {s_['hotspots']} | {s_['match']} | {s_['differs']} | {s_['cross_or_missing']} | {c['PASS']} / {c['FAIL']} |")
            for k_ in list(fails): fails[k_]=[x for x in fails[k_] if x[0]=='RU Light']
            for k_ in [k_ for k_,x in fails.items() if not x]: del fails[k_]
            continue
        at=[r['at'] for t in tags for r in res[t].values()]
        rows.append(f"| {app} | {vn} | {len(keys)} | {c['PASS']} | {c['FAIL']} | {c['NA']} | {c['NT']} | {c['RUN']} | {hm(max(plan[t]['exported'] for t in tags))} / {(min(at)[:5]+'–'+max(at)[:5]) if at else '—'} |")
        tot.update(c);tot['ALL']+=len(keys)
out=['**Объём (решение владельца 2026-12-31): кликами проверяется только RU Light; остальные варианты — «проверено скриптом, не прокликано».**','',f"Сгенерировано {datetime.datetime.now(datetime.UTC):%Y-%m-%d %H:%M} UTC скриптом `qa-state/runner/report.py`.",'',
'| Приложение | Вариант | Проверок в плане | PASS | FAIL | SKIPPED | NOT TESTED: проверить не удалось | NOT TESTED: ещё не запускалось | Выгрузка / прогон, UTC |','|---|---|---|---|---|---|---|---|---|']+rows+[
f"| **Итого RU Light (клики)** | | {tot['ALL']} | {tot['PASS']} | {tot['FAIL']} | {tot['NA']} | {tot['NT']} | {tot['RUN']} | |",'','### Остальные варианты: проверено скриптом, не прокликано','',
'Скрипт (`qa-state/runner/verify_variants.py`) проверяет, что переходы каждой области нажатия остаются внутри варианта, и сравнивает набор действий с RU Light. Он не проверяет, что экран открывается и выглядит верно. Переходы переключателя языка в другой вариант входят в столбец «ведут вне варианта».','',
'| Приложение | Вариант | Отметка | Областей нажатия | Совпали с RU Light | Отличаются | Ведут вне варианта | Ранее прокликано PASS / FAIL |','|---|---|---|---|---|---|---|---|']+other+['',
'### FAIL по видам (предварительно, до разбора)','']
if not fails: out.append('Пока нет.')
else:
    out+=['| Приложение | Что наблюдалось | Нажатий | Примеры: кадр, элемент, ожидалось, получено (скриншот в `full31/`) |','|---|---|---|---|']
    for (app,r),l in sorted(fails.items(),key=lambda x:(x[0][0],-len(x[1]))):
        ex='; '.join(f"`{x['f']}` «{x['l'] or x['name']}» → `{x.get('exp','')}`, `{x.get('got','')}` {x.get('shot','')} ({vn})" for vn,x in l[:3])
        out.append(f"| {app} | {r[:110]} | {len(l)} | {ex} |")
out+=['','### SKIPPED по причинам','','| Причина | Нажатий |','|---|---|']+[f'| {k} | {n} |' for k,n in skips.most_common()]
s=open(DOC).read(); a='<!-- generated -->';b='<!-- /generated -->'
s=s[:s.index(a)+len(a)]+'\n'+'\n'.join(out)+'\n'+s[s.index(b):]
open(DOC,'w').write(s)
print(dict(tot))
