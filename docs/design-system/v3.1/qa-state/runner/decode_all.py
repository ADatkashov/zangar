# Control export (header LZC|V[9]|A|C|chunks|len|L|total|ms|, shared line table) -> data/127-245566_<V>.json
import json,glob,os,re,time,collections
D='/root/.claude/projects/-home-user-zangar/'
def walk(o):
    if isinstance(o,str): yield o
    elif isinstance(o,list):
        for x in o: yield from walk(x)
    elif isinstance(o,dict):
        for x in o.values(): yield from walk(x)
parts=collections.defaultdict(dict)
for f in sorted(glob.glob(D+'**/tool-results/*.txt',recursive=True),key=os.path.getmtime):
    if time.strftime('%Y-%m-%d',time.gmtime(os.path.getmtime(f)))<'2026-12-31': continue  # today's exports only
    s=open(f,encoding='utf-8',errors='replace').read()
    if 'LZA|' not in s[:400]: continue
    try: s=next(x for x in walk(json.loads(s)) if x.startswith('LZA|'))
    except Exception: pass
    s=s.strip().strip('"')
    m=re.match(r'LZA\|([^|]+)\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|([\d/]+)\|(\d+)\|',s)
    if not m: continue
    v,A,c,n,l,L,total,ms=m.groups()
    body=s[m.end():].encode('utf-16-le','surrogatepass')[:2*int(l)].decode('utf-16-le','surrogatepass')
    if int(c)==0: parts[v,int(A)]={}
    parts[v,int(A)][int(c)]=(int(n),body,int(L),os.path.getmtime(f),total)
# sliced exports: drop slices left over from an earlier run of the same page#variant (older than its slice 0 by 10+ min)
first={v:max(x[3] for x in p.values()) for (v,A),p in parts.items() if A==0}
parts={(v,A):p for (v,A),p in parts.items() if v not in first or max(x[3] for x in p.values())>first[v]-600}
def unlz(z):
    u=z.encode('utf-16-le','surrogatepass'); z=[chr(u[i]|u[i+1]<<8) for i in range(0,len(u),2)]
    o=[];i=0
    while i<len(z):
        if z[i]=='§':
            d=int(''.join(z[i+1:i+4]),36);ln=int(''.join(z[i+4:i+6]),36);st=len(o)-d
            for k in range(ln): o.append(o[st+k])
            i+=6
        else: o.append(z[i]);i+=1
    return ''.join(o).encode('utf-16-le','surrogatepass').decode('utf-16-le','replace'),len(o)
def hot(line):
    q=line.split('^')
    return dict(x=int(q[0]),y=int(q[1]),w=int(q[2]),h=int(q[3]),t=q[4],a=q[5].split(';') if q[5] else [],fx=int(q[6]),hid=q[7],sc=[int(v) for v in q[8].split('.') if v],name=q[9],label='^'.join(q[10:]))
merged={};info=collections.defaultdict(list)
for (tag,A),p in sorted(parts.items()):
    n=p[min(p)][0]
    if len(p)!=n: print('INCOMPLETE',tag,A,sorted(p),n);continue
    j,L=unlz(''.join(p[i][1] for i in range(n)))
    if L!=p[min(p)][2]: print('LEN MISMATCH',tag,A,L,p[min(p)][2])
    d=json.loads(j);page,v=tag.split('#')
    m=merged.setdefault(tag,dict(page=page,v=v,flows=d['flows'],frames={},dead={},exported=0))
    m['exported']=max(m['exported'],p[min(p)][3])
    info[tag].append((A,len(d['frames']),p[min(p)][4]))
    for a in d['frames']:
        H=[hot(d['lines'][int(k,36)]) for k in a[6].split('.') if k]
        fr=dict(id=a[0],n=a[1],s=a[2],w=a[3],h=a[4],ov=a[5],H=H,SC=a[7])
        if len(a)==11: fr['op']=a[8];fr['ob']=a[9]
        fr['fp']=a[-1];m['frames'][fr['id']]=fr
for tag,m in merged.items():
    m['frames']=list(m['frames'].values())
    # sliced (Control) exports: write only when every slice is present
    tot=[str(t).split('/') for _,_,t in info[tag]]
    if any(int(b)>0 for _,b in tot):
        need=sum({int(b) for _,b in tot if int(b)>0})
        if sum(k for _,k,_ in info[tag])<need: print('PARTIAL, not written',tag,info[tag]);continue
    out='data/%s_%s.json'%(m['page'].replace(':','-'),m['v'])
    try: old=json.load(open(out))
    except Exception: old=None
    if not old or any(old.get(k)!=m[k] for k in ('frames','flows')):
        with open(out+'.tmp','w') as o: json.dump(m,o,ensure_ascii=False)
        os.replace(out+'.tmp',out); w='written'
    else: w='unchanged'
    print(w,tag,'frames',len(m['frames']),'hot',sum(len(f['H']) for f in m['frames']))
