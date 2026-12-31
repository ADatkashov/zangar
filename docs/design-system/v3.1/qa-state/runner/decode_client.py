import json,glob,os,re,time
D='/root/.claude/projects/-home-user-zangar/'
def walk(o):
    if isinstance(o,str): yield o
    elif isinstance(o,list):
        for x in o: yield from walk(x)
    elif isinstance(o,dict):
        for x in o.values(): yield from walk(x)
parts={}
files=glob.glob(D+'**/tool-results/*.txt',recursive=True)
for f in sorted(files,key=os.path.getmtime):
    s=open(f,encoding='utf-8',errors='replace').read()
    if 'LZ|127:102716#' not in s[:400]: continue
    try: s=next(x for x in walk(json.loads(s)) if x.startswith('LZ|'))
    except Exception: pass
    s=s.strip().strip('"')
    m=re.match(r'LZ\|([^|]+)\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|',s)
    if not m: continue
    tag,c,n,l,L=m.groups(); body=s[m.end():].encode('utf-16-le','surrogatepass')[:2*int(l)].decode('utf-16-le','surrogatepass')
    if int(c)==0: parts[tag]={}
    parts.setdefault(tag,{})[int(c)]=(int(n),body,int(L),os.path.getmtime(f))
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
merged={}
for tag,p in sorted([i for i in parts.items() if '.' in i[0]],key=lambda x:(x[0].split('.')[0],int(x[0].split('.')[1]))):
    n=p[min(p)][0]
    if len(p)!=n: print('INCOMPLETE',tag,sorted(p),n);continue
    j,L=unlz(''.join(p[i][1] for i in range(n)))
    if L!=p[min(p)][2]: print('LEN MISMATCH',tag,L,p[min(p)][2])
    d=json.loads(j)
    frames=[]
    for a in d['frames']:
        H=[]
        if a[6]:
            for line in re.split(r'\n(?=-?\d+\^-?\d+\^-?\d+\^)',a[6]):
                q=line.split('^')
                H.append(dict(x=int(q[0]),y=int(q[1]),w=int(q[2]),h=int(q[3]),t=q[4],a=q[5].split(';') if q[5] else [],fx=int(q[6]),hid=q[7],sc=[int(v) for v in q[8].split('.') if v],name=q[9],label='^'.join(q[10:])))
        fr=dict(id=a[0],n=a[1],s=a[2],w=a[3],h=a[4],ov=a[5],H=H,SC=a[7])
        if len(a) in (10,11): fr['op']=a[8];fr['ob']=a[9]
        if len(a) in (9,11): fr['fp']=a[-1]
        frames.append(fr)
    page,v=tag.split('#'); v=v.split('.')[0]
    m2=merged.setdefault((page,v),dict(page=page,v=v,flows=d['flows'],frames={},dead={},exported=0))
    for f in frames: m2['frames'][f['id']]=f
    m2['exported']=max(m2['exported'],p[min(p)][3])
for (page,v),d in merged.items():
    d['frames']=list(d['frames'].values())
    name=page.replace(':','-')+'_'+v
    json.dump(d,open('data/%s.json'%name,'w'),ensure_ascii=False)
    print(name,'frames',len(d['frames']),'hot',sum(len(f['H']) for f in d['frames']),time.strftime('%H:%M',time.gmtime(d['exported'])))
