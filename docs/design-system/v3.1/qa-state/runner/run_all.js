// node run.js <shard> <nshards> data/<tag>.json...   -> results/<tag>.<shard>.jsonl (resumable)
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),png=require('./png');
const [,,SI='0',SN='1',...FILES]=process.argv;const DEFS={a:JSON.parse(fs.readFileSync('vars.json')),c:JSON.parse(fs.readFileSync('vars_client.json'))};let DEF=DEFS.a,G={},GP='';
const LIMIT=+(process.env.LIMIT||1e9),ONLY=process.env.ONLY;
let br,pg,D,F,TAG,VW,VH,vars,clean=false,refs={};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const URL_=id=>{const d=id.replace(/:/g,'-');return `https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=${d}&starting-point-node-id=${d}&hide-ui=1&scaling=min-zoom`};
const cur=()=>{const m=pg.url().match(/[?&]node-id=([0-9]+)(?:-|%3A|:)([0-9]+)/);return m?m[1]+':'+m[2]:''};
async function newPage(){if(br)await br.close().catch(()=>{});br=await chromium.launch({proxy:{server:process.env.HTTPS_PROXY}});pg=await (await br.newContext({viewport:{width:VW,height:VH}})).newPage();clean=false;refs={};}
const geo=f=>{const s=Math.min(1,VW/f.w,VH/f.h);return {s,ox:(VW-f.w*s)/2,oy:(VH-f.h*s)/2,W:f.w*s,H:f.h*s}};
const shot=async f=>{const g=geo(f);return png(await pg.screenshot({clip:{x:Math.round(g.ox),y:Math.round(g.oy),width:Math.max(1,Math.round(g.W)),height:Math.max(1,Math.round(g.H))}}))};
const mae=(a,b)=>{let t=0,n=0;for(let i=0;i<a.g.length;i+=3){t+=Math.abs(a.g[i]-b.g[i]);n++}return t/n};
const ncc=(a,b)=>{let n=0,sa=0,sb=0,aa=0,bb=0,ab=0;for(let i=0;i<a.g.length;i+=3){const x=a.g[i],y=b.g[i];n++;sa+=x;sb+=y;aa+=x*x;bb+=y*y;ab+=x*y}const c=ab-sa*sb/n,va=aa-sa*sa/n,vb=bb-sb*sb/n;return va<1||vb<1?(mae(a,b)<8?1:0):c/Math.sqrt(va*vb)};
// overlays with a transparent or scrim background: compare only the opaque panel of the destination frame
const panel=(ref,img)=>{if(ref.g.length!==img.g.length)return null;const w=ref.w,h=ref.h,bg=ref.g[0],m=(x,y)=>Math.abs(ref.g[y*w+x]-bg)>12;let t=0,n=0;for(let y=3;y<h-3;y++)for(let x=3;x<w-3;x++)if(m(x,y)&&m(x-3,y)&&m(x+3,y)&&m(x,y-3)&&m(x,y+3)){t+=Math.abs(ref.g[y*w+x]-img.g[y*w+x]);n++}return n<8000||n>0.6*w*h?null:t/n};
async function stable(f,max=4000,gap=200){let p=await shot(f);const t=Date.now();while(Date.now()-t<max){await sleep(gap);const n=await shot(f);if(mae(p,n)<0.15)return n;p=n}return p}
async function load(id){wheeled={};await pg.goto(URL_(id),{timeout:90000,waitUntil:'domcontentloaded'});let prev;for(let i=0;i<60;i++){await sleep(600);const s=await pg.screenshot();if(prev&&s.equals(prev)&&s.length>15000&&i>2)break;prev=s}vars={...DEF};entry(id);clean=true;opened=false;scr=false}
async function jump(id){await pg.evaluate(u=>{history.pushState({},'',u);dispatchEvent(new PopStateEvent('popstate'))},URL_(id));const t=Date.now();while(cur()!==id&&Date.now()-t<3000)await sleep(50);if(cur()!==id){await sleep(500);await pg.evaluate(u=>{history.pushState({},'',u);dispatchEvent(new PopStateEvent('popstate'))},URL_(id));await sleep(800)}}
// state
const evalC=(c,v)=>c.split('&').every(k=>{if(k==='else')return true;const m=k.match(/^EQU\((.+?),(.*)\)$/);return m?String(v[m[1]])===m[2]:false});
const parse=a=>{if(a[0]!=='?')return {c:'',a};const i=a.indexOf('?',1);return {c:a.slice(1,i),a:a.slice(i+1)}};
const resolve=(h,v)=>{const l=h.a.map(parse);const any=l.some(x=>x.c&&x.c!=='else'&&evalC(x.c,v));return l.filter(x=>!x.c||(x.c==='else'?!any:evalC(x.c,v))).map(x=>x.a)};
const entry=id=>{for(const h of (F[id]||{H:[]}).H)if(String(h.t)[0]==='t'&&vars)applyV(h.a,vars)};
const applyV=(acts,v)=>{for(const a of acts)if(a.startsWith('V:')){const [k,val]=a.slice(2).split('=');v[k]=val==='true'?true:val==='false'?false:val}};
const visible=(h,v)=>h.hid===''||h.hid==='clip'?true:h.hid==='1'?false:v[h.hid.replace('~','')]===true;
// graph
let openers,preds,setters,pageDest,ovDest,flowStart;
function index(){const pre=D.page.replace(':','-')+'_';DEF=D.page==='127:102716'?DEFS.c:DEFS.a;if(GP!==pre){GP=pre;G={};for(const x of fs.readdirSync('data'))if(x.startsWith(pre))for(const f of JSON.parse(fs.readFileSync('data/'+x)).frames)G[f.id]={id:f.id,w:f.w,h:f.h,fp:f.fp,H:[]}}
 F={...G,...Object.fromEntries(D.frames.map(f=>[f.id,f]))};openers={};preds={};setters={};pageDest=new Set();ovDest=new Set();flowStart=new Set(D.flows.filter(x=>x[2]===D.v).map(x=>x[0]));
 for(const f of D.frames)for(const h of f.H)for(const x of h.a){const {c,a}=parse(x);const d=a.slice(2).split('@')[0];if(a[0]==='N'&&d!==f.id){pageDest.add(d);(preds[d]=preds[d]||[]).push({f,h,c,a})}if(a[0]==='O'||a[0]==='W'){ovDest.add(d);(openers[d]=openers[d]||[]).push({f,h,c,a})}
   if(a[0]==='V'){const [k,val]=a.slice(2).split('=');(setters[k+'='+val]=setters[k+'='+val]||[]).push({f,h})}}}
const overlayOnly=f=>ovDest.has(f.id)&&!pageDest.has(f.id)&&!flowStart.has(f.id);
const simple=e=>((e.h.fx||e.h.y+e.h.h<=e.f.h-90)&&e.h.x+e.h.w<=e.f.w?0:2)+(overlayOnly(e.f)?1:0)+(/200 ?%|text150|text200| 1024 /.test(e.f.n)?4:0);
const okEntry=(e,v)=>visible(e.h,v)&&e.h.hid!=='clip'&&e.h.t==='c'&&(!e.c||resolve(e.h,v).includes(e.a));
function chain(f,v,depth=0){ // opener steps from a page frame to overlay f
 if(!overlayOnly(f))return [];if(depth>4)return null;for(const e of [...(openers[f.id]||[])].sort((a,b)=>simple(a)-simple(b))){if(!okEntry(e,v)||e.f===f)continue;const c=chain(e.f,v,depth+1);if(c)return [...c,e]}return null}
// clicking
const barOf=(f,h)=>{let bar=f.h;for(const q of f.H)if(!(h&&f.H.indexOf(h)>f.H.indexOf(q)&&h.y+h.h>q.y)&&(q.fx||(q.name==='item'&&!q.sc.length&&q.y+q.h>f.h-30))&&q.y>f.h/2)bar=Math.min(bar,q.y);return bar};
function point(f,h){const over=f.H.slice(f.H.indexOf(h)+1).filter(q=>q.a.join()!==h.a.join()&&q.hid===''&&q.t==='c');
 for(const [px,py] of [[.5,.5],[.15,.5],[.85,.5],[.5,.2],[.5,.8],[.15,.2],[.85,.8],[.06,.5],[.94,.5],[.5,.06],[.5,.94],[.06,.08],[.94,.92]]){const x=h.x+h.w*px,y=h.y+h.h*py;if(!over.some(q=>x>=q.x&&x<=q.x+q.w&&y>=q.y&&y<=q.y+q.h))return {x,y}}return null}
// minimal deterministic scroll: content reaches at least to the element, so the requested delta is applied in full
async function click(f,h,pt,slow){const g=geo(f);let {x,y}=pt;let scrolled=false;const isBar=h.fx||(h.name==='item'&&!h.sc.length&&h.y+h.h>f.h-30);const bar=isBar?f.h:barOf(f,h);
 const wheel=async(mx,my,dx,dy)=>{(wheeled[f.id]=wheeled[f.id]||[]).push([mx,my,dx,dy]);await pg.mouse.move(g.ox+mx*g.s,g.oy+my*g.s);await pg.mouse.wheel(dx*g.s,dy*g.s);await sleep(slow?800:350);await stable(f,1500,120);scrolled=true};
 let inner=false;
 let sy=0;for(const i of h.sc){const c=f.SC[i];if(!c)continue;const [cx,cy0,cw,ch,dir]=c;const cy=cy0-sy;const right=Math.min(cx+cw,f.w),bottom=Math.min(cy+ch,bar);let dx=0,dy=0;
   if(dir!=='V'&&h.x+h.w>right)dx=h.x+h.w-right+4;if(dir!=='H'&&h.y-sy+h.h>bottom)dy=h.y-sy+h.h-bottom+4;if(!dx&&!dy)continue;inner=true;
   await wheel((cx+right)/2,(Math.max(cy,0)+bottom)/2,dx,dy);x-=dx;y-=dy;sy+=dy}
 if(!isBar&&!inner&&y>bar-3){if(f.ov==='V'||f.ov==='B'){const dy=h.y+h.h-bar+4;await wheel(f.w/2,f.h/2,0,dy);y-=dy}
   else if(h.y<bar-6)y=(h.y+bar)/2;else return {off:'below the visible area (y '+h.y+', bottom '+Math.round(bar)+') and the frame does not scroll',hard:true}}
 if(!inner&&x>f.w-3&&(f.ov==='H'||f.ov==='B')){const dx=h.x+h.w-f.w+4;await wheel(f.w/2,y,dx,0);x-=dx}
 if(x<0||x>f.w||y<0||y>f.h)return {off:'outside the frame at '+[Math.round(x),Math.round(y)]};
 await pg.mouse.click(g.ox+Math.min(x,f.w-2)*g.s,g.oy+Math.min(y,f.h-2)*g.s);return {scrolled}}
let opened=false,scr=false,wheeled={};
async function unscroll(f){const l=wheeled[f.id];if(!l)return;const g=geo(f);for(const [mx,my,dx,dy] of l){await pg.mouse.move(g.ox+mx*g.s,g.oy+my*g.s);await pg.mouse.wheel(dx?-4000:0,dy?-4000:0);await sleep(200)}delete wheeled[f.id];await stable(f,1500,120)}
async function goto_(f){const g=geo(f);const a=await shot(f);await jump(f.id);const t=Date.now();while(Date.now()-t<1200){await sleep(60);if(mae(a,await shot(f))>0.6)break}await stable(f,2000,120);await unscroll(f);entry(f.id)}
async function open(f,v,slow){ // show frame f, opening the overlay chain when needed
 const ch=chain(f,v);if(ch===null)return {err:'no visible opener for overlay'};const base=ch.length?ch[0].f:f;
 if(!clean){await load(base.id);Object.assign(vars,v);if(v!==vars)for(const k in DEF)v[k]=vars[k]}else{if(opened||scr||cur()===base.id){const o=D.frames.find(z=>z.id!==base.id&&!overlayOnly(z));await jump(o.id);await sleep(200)}await goto_(base)}
 opened=false;scr=false;await sleep(slow?1500:60);await unscroll(base);if(cur()!==base.id){await load(base.id);v=vars;if(cur()!==base.id)return {err:'base frame did not load',got:cur()}}
 const shots=[];for(const e of ch){await unscroll(e.f);const a=await stable(e.f,1500,120);shots.push(a);const p=point(e.f,e.h);if(!p)return {err:'opener covered'};const cl=await click(e.f,e.h,p,slow);if(cl.off)return {err:'opener '+cl.off};opened=true;await sleep(400);const b=await stable(e.f,2500);applyV(resolve(e.h,v),v);if(mae(a,b)<0.4)return {err:'opener '+e.f.id+' did not open overlay'}}
 return {base,chain:ch,shots}}
async function refShot(d){const k=d.id;if(!refs[k]){if(!clean)await load(d.id);else{await jump(d.id)}await sleep(900);refs[k]=await stable(d,3000,250);opened=false;scr=false}return refs[k]}
async function waitUrl(from,ms){const t=Date.now();while(cur()===from&&Date.now()-t<ms)await sleep(60);if(cur()!==from)await sleep(80);return cur()}
const P=(x={})=>({st:'PASS',...x}),FL=(x={})=>({st:'FAIL',...x}),NT=r=>({st:'NT',r}),NA=r=>({st:'NA',r});
async function attempt(t,slow){const {f,h,req}=t;if(h.a.some(a=>a[0]==='?'))slow=true;
 const big=D.page==='127:245566'?[Math.max(1440,f.w+40),Math.max(1160,f.h+260)]:[Math.max(600,f.w+40),Math.max(1120,f.h+260)];if(big[0]!==VW||big[1]!==VH){[VW,VH]=big;await pg.setViewportSize({width:VW,height:VH});clean=false;refs={}}
const extra=slow?1500:0;
 if(h.t==='c'&&!point(f,h))return NA('fully covered by child hotspots');
 const dirtyVars=vars&&Object.keys(DEF).some(k=>vars[k]!==DEF[k]);
 if(slow||req.length||dirtyVars||!clean){const c=chain(f,DEF);await load(c&&c.length?c[0].f.id:f.id)}
 const v=vars;
 // a state may need earlier states first (order status machine): satisfy the setter's own conditions, then click it
 const reach=async(k,val,seen)=>{if(String(v[k])===val)return true;const key=k+'='+val;if(seen.has(key)||seen.size>12)return false;const nx=new Set(seen).add(key);
   const list=[...(setters[key]||[])].filter(e=>e.h.hid!=='clip'&&(e.h.t==='c'||e.h.t[0]==='t')&&chain(e.f,v)!==null).sort((a,b)=>simple(a)-simple(b));let tried=0;
   // many states are set by an after-delay trigger on a frame: showing that frame sets the variable
   for(const e of list.filter(e=>e.h.t[0]==='t').slice(0,3)){const o=await open(e.f,v,slow);if(o.err)continue;await sleep(600+extra);applyV(resolve(e.h,v),v);opened=true;if(String(v[k])===val)return true}
   for(const e of list.filter(e=>e.h.t==='c')){const x=e.h.a.map(parse).find(x=>x.a==='V:'+key);const need=x&&x.c&&x.c!=='else'?x.c.split('&').map(c=>c.match(/^EQU\((.+?),(.*)\)$/)).filter(Boolean):[];
     let ok=true;for(const m of need)if(!await reach(m[1],m[2],nx)){ok=false;break}
     if(!ok||!visible(e.h,v)||!resolve(e.h,v).includes('V:'+key))continue;if(++tried>3)break;
     const o=await open(e.f,v,slow);if(o.err)continue;const p=point(e.f,e.h);if(!p)continue;const acts=resolve(e.h,v);const c=await click(e.f,e.h,p,slow);if(c.off)continue;await sleep(900+extra);applyV(acts,v);opened=true;return true}
   return false};
 for(const [k,val] of req)if(!await reach(k,val,new Set()))return NT(`state ${k}=${val} has no reachable setter hotspot`);
 if(!visible(h,v))return NT('hidden in this state');
 const acts=resolve(h,v);if(!acts.length)return NA('no action in this state (condition false)');
 const nav=acts.find(a=>!a.startsWith('V:'));const kind=nav?nav[0]:'V';const dest=nav&&nav.length>2?nav.slice(2).split('@')[0]:'';
 if(h.t!=='c'&&h.t[0]!=='t')return NT('trigger '+h.t+' not exercised');
 if(kind==='U')return NA('external URL');
 if(kind==='N'&&dest===f.id)return NA('navigates to itself: no observable effect');
 if('OW'.includes(kind)&&!F[dest])return FL({r:'destination not found in export',exp:dest});
 if((kind==='O'||kind==='W')&&Math.abs(F[dest].w-f.w)>1)return NT('overlay frame width differs from the screen under it; content cannot be compared, check by hand');
 let ref;if(kind==='O'||kind==='W')ref=await refShot(F[dest]);
 const p=point(f,h);if(h.t==='c'&&!p)return NA('fully covered by child hotspots');
 if(kind==='B'&&!overlayOnly(f)){const pr=(preds[f.id]||[]).filter(e=>okEntry(e,v)&&chain(e.f,v)!==null&&e.h!==h).sort((a,b)=>simple(a)-simple(b));
   if(!pr.length)return NA(flowStart.has(f.id)?'flow entry frame: nothing to go back to':'no visible path into this frame, Back has no history');
   let got;for(const e of pr.slice(0,slow?3:1)){const o=await open(e.f,v,slow);if(o.err){got=o.err;continue}const pp=point(e.f,e.h);if(!pp)continue;const ea=resolve(e.h,v);const c0=await click(e.f,e.h,pp,slow);if(c0.scrolled)scr=true;applyV(ea,v);const at=await waitUrl(o.base.id,2000+extra);if(at!==f.id){got='setup click on '+e.f.id+' went to '+at;continue}
     await sleep(350+extra);const c=await click(f,h,p,slow);if(c.scrolled)scr=true;const r=await waitUrl(f.id,1800+extra);return r===o.base.id?P({exp:o.base.id,got:r,via:e.f.id}):FL({r:r===f.id?'Back did nothing':'Back went elsewhere',exp:o.base.id,got:r,via:e.f.id})}
   return NT('could not build history: '+got)}
 const o=await open(f,v,slow);if(o.err)return NT(o.err);const base=o.base,inOv=o.chain.length>0;
 if(h.t[0]==='t'){const s=parseFloat(h.t.slice(1));if(kind!=='N')return NT('timeout with '+kind);if(slow){await load(f.id)}const r=await waitUrl(f.id,s*1000+(slow?5000:3000));return r===dest?P({got:r}):FL({r:'timeout did not navigate',exp:dest,got:r})}
 await unscroll(f);let before;if(kind!=='N')before=await stable(f,1500,120);
 const c=await click(f,h,p,slow);if(c.scrolled){scr=true}
 if(c.off)return c.hard?FL({r:c.off,exp:dest}):NT('could not click: '+c.off);
 applyV(acts,v);
 if(kind==='N'){const r=await waitUrl(base.id,1500+extra);return r===dest?P({got:r}):FL({r:r===base.id?'click did nothing':'went to another frame',exp:dest,got:r})}
 await sleep(400+extra);const after=await stable(f,2500+extra);opened=true;const moved=cur()!==base.id;
 const changed=mae(before,after)>0.3||c.scrolled;
 if(kind==='O'||kind==='W'){if(moved)return FL({r:'navigated instead of overlay',exp:dest,got:cur()});
   const same=after.g.length===ref.g.length;const n=same?ncc(after,ref):0,d=same?mae(after,ref):99;
   if(!c.scrolled&&mae(before,after)<0.4)return mae(before,ref)<1?NA('overlay identical to current screen: no observable effect'):FL({r:'overlay did not open',exp:dest});
   let pm=panel(ref,after);
   // destination shorter than the screen under it: find where its opaque panel sits
   if(!(n>0.9||d<3)&&pm===null&&ref.w===after.w&&after.h>ref.h){for(let off=0;off<=after.h-ref.h;off+=1){const q=panel(ref,{w:ref.w,h:ref.h,g:after.g.slice(off*ref.w,(off+ref.h)*ref.w)});if(q!==null&&(pm===null||q<pm)){pm=q;if(q<1)break}}}
   if(!(n>0.9||d<3)&&pm!==null&&pm<2.5)return P({note:'opaque panel of the overlay matches the destination',panel:+pm.toFixed(2)});
   return n>0.9||d<3?P({ncc:+n.toFixed(2),mae:+d.toFixed(1)}):n>0.6?NT('overlay opened but content not confirmed as destination (ncc '+n.toFixed(2)+')'):FL({r:'overlay shown differs from destination',exp:dest,ncc:+n.toFixed(2)})}
 if(kind==='X'||kind==='B'){if(kind==='X'&&!inOv)return NA('Close outside an overlay');const want=kind==='X'?o.shots[0]:o.shots[o.shots.length-1];
   if(moved)return FL({r:'left the screen instead of closing the overlay',got:cur()});const d=mae(after,want);
   return d<1.5?P({note:'returned to the pre-overlay screen',mae:+d.toFixed(2)}):!changed?FL({r:(kind==='X'?'Close':'Back')+' did nothing'}):NT('overlay changed but result differs from the screen before it (mae '+d.toFixed(1)+')')}
 return NT((kind==='V'?'sets variable only':'action '+kind)+': '+(changed?'screen changed':'no visible change')+', expected state not verified')}
function tests(){const out=[];for(const f of D.frames){const seen={};f.H.forEach((h,i)=>{const sig=[h.x,h.y,h.w,h.h,h.t,h.a.join(';')].join();if(seen[sig]!==undefined)return;seen[sig]=i;
   if(h.hid==='1'){out.push({f,h,i,br:'',req:[],na:'layer is invisible with no variable binding'});return}
   const req=[];if(h.hid&&h.hid!=='clip'&&DEF[h.hid.replace('~','')]!==true)req.push([h.hid.replace('~',''),'true']);
   const conds=[...new Set(h.a.map(a=>parse(a).c).filter(c=>c&&c!=='else'))];
   const d=resolve(h,DEF);if(d.length||!conds.length)out.push({f,h,i,br:'',req});
   for(const c of conds){if(d.length&&evalC(c,DEF))continue;const r=[...req];for(const k of c.split('&')){const m=k.match(/^EQU\((.+?),(.*)\)$/);if(m)r.push([m[1],m[2]])}out.push({f,h,i,br:c,req:r})}})}return out}
const DYN=(f,v)=>f.H.some(q=>q.hid&&q.hid!=='1'&&q.hid!=='clip'&&(v[q.hid.replace('~','')]===true)!==(DEF[q.hid.replace('~','')]===true));
const dfp=t=>{const a=t.h.a.map(x=>parse(x).a).find(a=>'NOW'.includes(a[0]));return a&&F[a.slice(2).split('@')[0]]?F[a.slice(2).split('@')[0]].fp:undefined};
module.exports={tests:(d)=>{D=d;index();return tests().map(t=>({k:`${t.f.id}|${t.i}|${t.br}`,sfp:t.f.fp,dfp:dfp(t),ov:isOv(t)}))}};
const isOv=t=>t.h.a.some(a=>'OWXB'.includes(a.split('?').pop()[0]))||overlayOnly(t.f);
if(require.main===module)(async()=>{let count=0;
for(const file of FILES){D=JSON.parse(fs.readFileSync(file));TAG=path.basename(file,'.json');index();
 VW=D.page==='127:245566'?1440:600;VH=D.page==='127:245566'?1160:1120;
 const out=`results/${TAG}.${SI}.jsonl`;const done=new Map();for(const x of fs.readdirSync('results'))if(x.startsWith(TAG+'.'))for(const l of fs.readFileSync('results/'+x,'utf8').split('\n').filter(Boolean)){const r=JSON.parse(l);done.set(r.k,r)}
 let T=tests().filter(t=>D.frames.indexOf(t.f)%+SN===+SI).map(t=>({...t,k:`${t.f.id}|${t.i}|${t.br}`})).filter(t=>{const r=done.get(t.k);return !r||r.sfp!==t.f.fp||r.dfp!==dfp(t)});
 if(ONLY)T=T.filter(t=>t.k.match(ONLY));if(process.env.OVERLAYS)T=T.filter(isOv);
 {const seen=new Set(),one=[],more=[];for(const t of T){const g=[t.f.n,t.f.s.replace(/ \u00b7 [^/]*$/,''),t.h.name,t.h.label,t.h.a.map(a=>a.split(':')[0]).join(),t.br].join('|');(seen.has(g)?more:one).push(t);seen.add(g)}T=[...one,...more]}
 if(!T.length)continue;await newPage();let n=0,fails=0;
 for(const t of T){if(count>=LIMIT)break;count++;const t0=Date.now();let r;
  try{if(t.na)r=NA(t.na);else{r=await attempt(t,false);
     if(r.st==='FAIL'||(r.st==='NT'&&!/setter|variable only|timeout with|not exercised|no visible opener|no visible change/.test(r.r))){const a=r;clean=false;r=await attempt(t,true);r.first=a.st+': '+a.r;r.method=2}
     if(r.st==='FAIL'&&fails++<300){r.shot=`shots/${TAG}_${t.k.replace(/[^0-9a-z]/gi,'_')}.png`;await pg.screenshot({path:r.shot}).catch(()=>{});clean=false}}}
  catch(e){r=NT('script error: '+e.message.split('\n')[0].slice(0,120));await newPage();}
 if(r.st==='FAIL'&&r.r==='went to another frame'&&t.h.a.some(a=>a[0]==='?'&&a.split('?').pop().slice(2)===r.got))r={...r,st:'NT',r:'conditional navigation took another of its configured branches; tracked state uncertain, check by hand'};
 if(r.st==='FAIL'&&r.got&&t.f.H.slice(t.i+1).some(q=>q.a.join()!==t.h.a.join()&&!q.sc.length&&q.a.some(a=>a.split('?').pop().slice(2).split('@')[0]===r.got)))r={...r,st:'NT',r:'click landed on a control drawn over this element (covered or runner artefact), check by hand'};
 if(r.st==='FAIL'&&vars&&DYN(t.f,vars))r={...r,st:'NT',r:'screen has layers toggled by a variable in this state; exported geometry may be wrong, check by hand ('+r.r+')'};
  fs.appendFileSync(out,JSON.stringify({k:t.k,f:t.f.id,i:t.i,br:t.br,l:t.h.label,name:t.h.name,xy:[t.h.x,t.h.y,t.h.w,t.h.h],a:t.h.a.join(';').slice(0,160),sfp:t.f.fp,dfp:dfp(t),...r,ms:Date.now()-t0,at:new Date().toISOString().slice(11,19)})+'\n');
  if(++n%300===0)await newPage();}
 console.log('done',TAG,SI,n)}
if(br)await br.close();})();
