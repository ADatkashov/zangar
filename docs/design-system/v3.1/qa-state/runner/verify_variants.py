# Script check of the variants that are not clicked (owner decision 2026-12-31): links of each hotspot
# must resolve inside the variant and match the RU Light structure. Run from the runner folder (needs data/).
import json,collections,re,sys
APPS=[('Client','127-102716'),('Business','127-140442'),('Pro','127-202323'),('Control','127-245566')]
VARS=[('RU Dark','D'),('KK Light','K'),('KK Dark','KD'),('EN Light','E'),('EN Dark','ED')]
load=lambda p,v:json.load(open(f'data/{p}_{v}.json'))
def act(a):
    c=''
    if a[0]=='?':
        i=a.index('?',1); c,a=a[1:i],a[i+1:]
    return c,a[0],(a[2:].split('@')[0] if a[0] in 'NOSW' else a[2:])
# Roles screens live in one shared section, so the export files them under RU Light; their own variant
# was confirmed from frame text and colour mode (control.md, 2026-12-31).
SHARED={'D':'365:228952','K':'365:229614','E':'365:230276'}
def index(d,extra=()):
    F={f['id']:f for f in list(extra)+d['frames']}
    sec=lambda f:re.sub(r'\s*·\s*(KK|EN|RU)?\s*(Light|Dark).*$','',f['s'],flags=re.I).strip()
    sig={i:(f['w'],f['ov'],tuple(sorted(act(a)[1] for h in f['H'] for a in h['a']))) for i,f in F.items()}
    H=[]
    for i,f in F.items():
        for h in f['H']:
            out=[];parts=[]
            for c,k,t in map(act,h['a']):
                if k in 'NOSW':
                    if t not in F: out.append((k,t))
                    parts.append((c.split('(')[0],k,sig.get(t)))
                else: parts.append((c.split('(')[0],k,t))
            nm=h['name'] if re.match(r'^[A-Za-z0-9/ _.-]+$',h['name']) else ''
            H.append((i,h,out,(f['ov'],nm,tuple((c,k) for c,k,_ in parts))))
    return F,H
res={}
for app,p in APPS:
    BF,BH=index(load(p,'R'))
    for vn,v in VARS:
        extra=[f for f in load(p,'R')['frames'] if f['id']==SHARED.get(v)] if app=='Control' else []
        F,H=index(load(p,v),extra)
        base=collections.Counter(x[3] for x in BH)
        others={i:o for o,q in VARS+[('RU Light','R')] if q!=v for i in [f['id'] for f in load(p,q)['frames']]}
        ok=diff=0;bad=[];un=[]
        for i,h,out,s in H:
            if out: bad.append((i,h['name'],h.get('label',''),[(k,t,others.get(t,'нигде')) for k,t in out]))
            elif base[s]>0: base[s]-=1;ok+=1
            else: diff+=1;un.append((i,h['name']))
        res[f'{app} {vn}']={'frames':len(F),'base_frames':len(BF),'hotspots':len(H),'base_hotspots':len(BH),'match':ok,'differs':diff,'cross_or_missing':len(bad),'all_outside':bad,'ru_only':sum(base.values()),'examples_differs':un[:40]}
json.dump(res,open('results/script_variants.json','w'),ensure_ascii=False,indent=1)
for k,r in res.items(): print(f"{k:18} frames {r['frames']}/{r['base_frames']} hot {r['hotspots']}/{r['base_hotspots']} match {r['match']} differs {r['differs']} outside {r['cross_or_missing']} ru_only {r['ru_only']}")
