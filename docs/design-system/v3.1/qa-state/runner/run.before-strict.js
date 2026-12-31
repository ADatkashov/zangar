// node run.js <shard> <nshards> data/<tag>.json...   -> results/<tag>.<shard>.jsonl (resumable)
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),png=require('./png');
const [,,SI='0',SN='1',...FILES]=process.argv;const DEF=JSON.parse(fs.readFileSync('vars.json'));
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
async function stable(f,max=4000,gap=200){let p=await shot(f);const t=Date.now();while(Date.now()-t<max){await sleep(gap);const n=await shot(f);if(mae(p,n)<0.15)return n;p=n}return p}
async function load(id){await pg.goto(URL_(id),{timeout:90000,waitUntil:'domcontentloaded'});let prev;for(let i=0;i<50;i++){await sleep(1000);const s=await pg.screenshot();if(prev&&s.equals(prev)&&s.length>15000&&i>2)break;prev=s}vars={...DEF};clean=true;opened=false;scr=false}
async function jump(id){await pg.evaluate(u=>{history.pushState({},'',u);dispatchEvent(new PopStateEvent('popstate'))},URL_(id));const t=Date.now();while(cur()!==id&&Date.now()-t<3000)await sleep(50);if(cur()!==id){await sleep(500);await pg.evaluate(u=>{history.pushState({},'',u);dispatchEvent(new PopStateEvent('popstate'))},URL_(id));await sleep(800)}}
// state
const evalC=(c,v)=>c.split('&').every(k=>{if(k==='else')return true;const m=k.match(/^EQU\((.+?),(.*)\)$/);return m?String(v[m[1]])===m[2]:false});
const parse=a=>{if(a[0]!=='?')return {c:'',a};const i=a.indexOf('?',1);return {c:a.slice(1,i),a:a.slice(i+1)}};
const resolve=(h,v)=>{const l=h.a.map(parse);const any=l.some(x=>x.c&&x.c!=='else'&&evalC(x.c,v));return l.filter(x=>!x.c||(x.c==='else'?!any:evalC(x.c,v))).map(x=>x.a)};
const applyV=(acts,v)=>{for(const a of acts)if(a.startsWith('V:')){const [k,val]=a.slice(2).split('=');v[k]=val==='true'?true:val==='false'?false:val}};
const visible=(h,v)=>h.hid===''||h.hid==='clip'?true:h.hid==='1'?false:v[h.hid.replace('~','')]===true;
// graph
let openers,preds,setters,pageDest,ovDest,flowStart;
function index(){F=Object.fromEntries(D.frames.map(f=>[f.id,f]));openers={};preds={};setters={};pageDest=new Set();ovDest=new Set();flowStart=new Set(D.flows.filter(x=>x[2]===D.v).map(x=>x[0]));
 for(const f of D.frames)for(const h of f.H)for(const x of h.a){const {c,a}=parse(x);const d=a.slice(2).split('@')[0];if(a[0]==='N'&&d!==f.id){pageDest.add(d);(preds[d]=preds[d]||[]).push({f,h,c,a})}if(a[0]==='O'||a[0]==='W'){ovDest.add(d);(openers[d]=openers[d]||[]).push({f,h,c,a})}
   if(a[0]==='V'){const [k,val]=a.slice(2).split('=');(setters[k+'='+val]=setters[k+'='+val]||[]).push({f,h})}}}
const overlayOnly=f=>ovDest.has(f.id)&&!pageDest.has(f.id)&&!flowStart.has(f.id);
const simple=e=>((e.h.fx||e.h.y+e.h.h<=e.f.h-90)&&e.h.x+e.h.w<=e.f.w?0:2)+(overlayOnly(e.f)?1:0);
const okEntry=(e,v)=>visible(e.h,v)&&e.h.hid!=='clip'&&e.h.t==='c'&&(!e.c||resolve(e.h,v).includes(e.a));
function chain(f,v,depth=0){ // opener steps from a page frame to overlay f
 if(!overlayOnly(f))return [];if(depth>4)return null;for(const e of [...(openers[f.id]||[])].sort((a,b)=>simple(a)-simple(b))){if(!okEntry(e,v)||e.f===f)continue;const c=chain(e.f,v,depth+1);if(c)return [...c,e]}return null}
// clicking
function point(f,h){const over=f.H.slice(f.H.indexOf(h)+1).filter(q=>q.a.join()!==h.a.join()&&q.hid===''&&q.t==='c');
 for(const [px,py] of [[.5,.5],[.15,.5],[.85,.5],[.5,.2],[.5,.8],[.15,.2],[.85,.8],[.06,.5],[.94,.5],[.5,.06],[.5,.94],[.06,.08],[.94,.92]]){const x=h.x+h.w*px,y=h.y+h.h*py;if(!over.some(q=>x>=q.x&&x<=q.x+q.w&&y>=q.y&&y<=q.y+q.h))return {x,y}}return null}
function profile(a,b,axis,r,max){ // shift s with b[t]==a[t+s] inside rect r (screen px)
 const [x0,y0,x1,y1]=r.map(Math.round);const L=axis?x1-x0:y1-y0;const vec=(im,i)=>{const out=[];if(axis){for(let y=y0;y<y1;y+=3)out.push(im.g[y*im.w+x0+i])}else{for(let x=x0;x<x1;x+=2)out.push(im.g[(y0+i)*im.w+x])}return out};
 const A=[],B=[];for(let i=0;i<L;i++){A.push(vec(a,i));B.push(vec(b,i))}let best=1e9,bs=0;const lo=Math.floor(L*.15),hi=Math.floor(L*.75);
 for(let s=0;s<L*.85&&s<=max+2;s++){let t=0,n=0;for(let i=lo;i<Math.min(hi,L-s-Math.floor(L*.1));i+=2){const p=A[i+s],q=B[i];for(let k=0;k<p.length;k++)t+=Math.abs(p[k]-q[k]);n+=p.length}if(n<200)break;const e=t/n+s*0.0005;if(e<best){best=e;bs=s}}return bs}
async function click(f,h,pt,slow){const g=geo(f);let {x,y}=pt;let scrolled=false;
 let bar=f.h;for(const q of f.H)if(q.fx&&q.y>f.h/2)bar=Math.min(bar,q.y);
 for(const i of h.sc){const c=f.SC[i];if(!c)continue;const [cx,cy,cw,ch,dir]=c;let dx=0,dy=0;if(dir!=='V'&&x>cx+cw-4)dx=x-(cx+cw/2);if(dir!=='H'&&y>Math.min(cy+ch,f.h)-4)dy=y-(cy+ch/2);if(!dx&&!dy)continue;
   const vy=Math.min(cy+ch/2,f.h-20);const a=await shot(f);await pg.mouse.move(g.ox+Math.min(cx+cw/2,f.w-10)*g.s,g.oy+vy*g.s);await pg.mouse.wheel(dx*g.s,dy*g.s);await sleep(slow?900:500);const b=await stable(f,1500,150);
   const r=[Math.max(0,cx*g.s),Math.max(0,cy*g.s),Math.min(g.W,(cx+cw)*g.s,a.w),Math.min(g.H,(cy+ch)*g.s,a.h)];const sh=profile(a,b,dx?1:0,r,(dx||dy)*g.s)/g.s;if(dx)x-=sh;else y-=sh;scrolled=true}
 if(!h.fx&&!h.sc.length&&(y>bar-6||y>f.h-6)){const dy=y-bar*0.5;const a=await shot(f);await pg.mouse.move(g.ox+g.W/2,g.oy+g.H/2);await pg.mouse.wheel(0,dy*g.s);await sleep(slow?900:450);const b=await stable(f,1500,150);
   y-=profile(a,b,0,[0,0,a.w,Math.min(a.h,bar*g.s)],dy*g.s)/g.s;scrolled=true}
 if(x<0||x>f.w||y<0||y>f.h)return {off:[Math.round(x),Math.round(y)],scrolled};
 await pg.mouse.click(g.ox+Math.min(x,f.w-2)*g.s,g.oy+Math.min(y,f.h-2)*g.s);return {scrolled}}
let opened=false,scr=false;
async function open(f,v,slow){ // show frame f, opening the overlay chain when needed
 const ch=chain(f,v);if(ch===null)return {err:'no visible opener for overlay'};const base=ch.length?ch[0].f:f;
 if(!clean){await load(base.id);Object.assign(vars,v);if(v!==vars)for(const k in DEF)v[k]=vars[k]}else{if(opened||scr||cur()===base.id){const o=D.frames.find(z=>z.id!==base.id&&!overlayOnly(z));await jump(o.id);await sleep(200)}await jump(base.id)}
 opened=false;scr=false;await sleep(slow?1500:300);await stable(base,2500,150);if(cur()!==base.id){await load(base.id);v=vars;if(cur()!==base.id)return {err:'base frame did not load',got:cur()}}
 for(const e of ch){const a=await shot(e.f);const p=point(e.f,e.h);if(!p)return {err:'opener covered'};await click(e.f,e.h,p,slow);opened=true;await sleep(400);const b=await stable(e.f,2500);applyV(resolve(e.h,v),v);if(mae(a,b)<0.4)return {err:'opener '+e.f.id+' did not open overlay'}}
 return {base,chain:ch}}
async function refShot(d){const k=d.id;if(!refs[k]){if(!clean)await load(d.id);else{await jump(d.id)}await sleep(900);refs[k]=await stable(d,3000,250);opened=false;scr=false}return refs[k]}
async function waitUrl(from,ms){const t=Date.now();while(cur()===from&&Date.now()-t<ms)await sleep(60);if(cur()!==from)await sleep(80);return cur()}
const P=(x={})=>({st:'PASS',...x}),FL=(x={})=>({st:'FAIL',...x}),NT=r=>({st:'NT',r}),NA=r=>({st:'NA',r});
async function attempt(t,slow){const {f,h,req}=t;const extra=slow?1500:0;
 if(h.t==='c'&&!point(f,h))return NA('fully covered by child hotspots');
 const dirtyVars=vars&&Object.keys(DEF).some(k=>vars[k]!==DEF[k]);
 if(slow||req.length||dirtyVars||!clean){const c=chain(f,DEF);await load(c&&c.length?c[0].f.id:f.id)}
 const v=vars;
 for(const [k,val] of req){if(String(v[k])===val)continue;const list=(setters[k+'='+val]||[]).filter(e=>visible(e.h,v)&&e.h.hid!=='clip'&&e.h.t==='c'&&resolve(e.h,v).includes('V:'+k+'='+val)&&chain(e.f,v)!==null).sort((a,b)=>simple(a)-simple(b));
   let done=false;for(const e of list.slice(0,3)){const o=await open(e.f,v,slow);if(o.err)continue;const p=point(e.f,e.h);if(!p)continue;const acts=resolve(e.h,v);await click(e.f,e.h,p,slow);await sleep(900+extra);applyV(acts,v);opened=true;done=true;break}
   if(!done)return NT(`state ${k}=${val} has no reachable setter hotspot`)}
 if(!visible(h,v))return NT('hidden in this state');
 const acts=resolve(h,v);if(!acts.length)return NA('no action in this state (condition false)');
 const nav=acts.find(a=>!a.startsWith('V:'));const kind=nav?nav[0]:'V';const dest=nav&&nav.length>2?nav.slice(2).split('@')[0]:'';
 if(h.t!=='c'&&h.t[0]!=='t')return NT('trigger '+h.t+' not exercised');
 if(kind==='U')return NA('external URL');
 if(kind==='N'&&dest===f.id)return NA('navigates to itself: no observable effect');
 if('NOW'.includes(kind)&&!F[dest])return FL({r:'destination not found in export',exp:dest});
 let ref;if(kind==='O'||kind==='W')ref=await refShot(F[dest]);
 const p=point(f,h);if(h.t==='c'&&!p)return NA('fully covered by child hotspots');
 if(kind==='B'&&!overlayOnly(f)){const pr=(preds[f.id]||[]).filter(e=>okEntry(e,v)&&chain(e.f,v)!==null&&e.h!==h).sort((a,b)=>simple(a)-simple(b));
   if(!pr.length)return NA(flowStart.has(f.id)?'flow entry frame: nothing to go back to':'no visible path into this frame, Back has no history');
   let got;for(const e of pr.slice(0,slow?3:1)){const o=await open(e.f,v,slow);if(o.err){got=o.err;continue}const pp=point(e.f,e.h);if(!pp)continue;const ea=resolve(e.h,v);const c0=await click(e.f,e.h,pp,slow);if(c0.scrolled)scr=true;applyV(ea,v);const at=await waitUrl(o.base.id,2000+extra);if(at!==f.id){got='setup click on '+e.f.id+' went to '+at;continue}
     await sleep(350+extra);const c=await click(f,h,p,slow);if(c.scrolled)scr=true;const r=await waitUrl(f.id,1800+extra);return r===o.base.id?P({exp:o.base.id,got:r,via:e.f.id}):FL({r:r===f.id?'Back did nothing':'Back went elsewhere',exp:o.base.id,got:r,via:e.f.id})}
   return NT('could not build history: '+got)}
 const o=await open(f,v,slow);if(o.err)return NT(o.err);const base=o.base,inOv=o.chain.length>0;
 if(h.t[0]==='t'){const s=parseFloat(h.t.slice(1));if(kind!=='N')return NT('timeout with '+kind);if(slow){await load(f.id)}const r=await waitUrl(f.id,s*1000+(slow?5000:3000));return r===dest?P({got:r}):FL({r:'timeout did not navigate',exp:dest,got:r})}
 let before;if(kind!=='N')before=await stable(f,1500,120);
 const c=await click(f,h,p,slow);if(c.scrolled){scr=true;before=null}
 if(c.off)return NT('could not scroll into view '+c.off);
 applyV(acts,v);
 if(kind==='N'){const r=await waitUrl(base.id,1500+extra);return r===dest?P({got:r}):FL({r:r===base.id?'click did nothing':'went to another frame',exp:dest,got:r})}
 await sleep(400+extra);const after=await stable(f,2500+extra);opened=true;const moved=cur()!==base.id;
 if(kind==='O'||kind==='W'){if(moved)return FL({r:'navigated instead of overlay',exp:dest,got:cur()});const n=after.g.length===ref.g.length?ncc(after,ref):null;
   if(before&&mae(before,after)<0.4)return mae(before,ref)<1?NA('overlay identical to current screen: no observable effect'):FL({r:'overlay did not open',exp:dest});
   return n===null||n>0.6?P({ncc:n&&+n.toFixed(2)}):FL({r:'overlay shown differs from destination',exp:dest,ncc:+n.toFixed(2)})}
 if(!before)return NT('cannot verify '+kind+' after scrolling');
 const ch=mae(before,after);
 if(kind==='X'){if(!inOv)return NA('Close outside an overlay');return ch>0.4||moved?P():FL({r:'Close did nothing'})}
 if(kind==='B')return ch>0.4||moved?P():FL({r:'Back did nothing in overlay'});
 if(kind==='V')return ch>0.08?P({note:'state change visible'}):NT('sets variable only, no visible change on this screen');
 return ch>0.25?P():NT('no visible change for action '+kind)}
function tests(){const out=[];for(const f of D.frames){const seen={};f.H.forEach((h,i)=>{const sig=[h.x,h.y,h.w,h.h,h.t,h.a.join(';')].join();if(seen[sig]!==undefined)return;seen[sig]=i;
   if(h.hid==='1'){out.push({f,h,i,br:'',req:[],na:'layer is invisible with no variable binding'});return}
   const req=[];if(h.hid&&h.hid!=='clip'&&DEF[h.hid.replace('~','')]!==true)req.push([h.hid.replace('~',''),'true']);
   const conds=[...new Set(h.a.map(a=>parse(a).c).filter(c=>c&&c!=='else'))];
   const d=resolve(h,DEF);if(d.length||!conds.length)out.push({f,h,i,br:'',req});
   for(const c of conds){if(d.length&&evalC(c,DEF))continue;const r=[...req];for(const k of c.split('&')){const m=k.match(/^EQU\((.+?),(.*)\)$/);if(m)r.push([m[1],m[2]])}out.push({f,h,i,br:c,req:r})}})}return out}
module.exports={tests:(d)=>{D=d;index();return tests()}};
if(require.main===module)(async()=>{let count=0;
for(const file of FILES){D=JSON.parse(fs.readFileSync(file));TAG=path.basename(file,'.json');index();
 VW=D.page==='127:245566'?1440:600;VH=D.page==='127:245566'?1100:1000;
 const out=`results/${TAG}.${SI}.jsonl`;const done=new Set();for(const x of fs.readdirSync('results'))if(x.startsWith(TAG+'.'))for(const l of fs.readFileSync('results/'+x,'utf8').split('\n').filter(Boolean))done.add(JSON.parse(l).k);
 let T=tests().filter(t=>D.frames.indexOf(t.f)%+SN===+SI).map(t=>({...t,k:`${t.f.id}|${t.i}|${t.br}`})).filter(t=>!done.has(t.k));
 if(ONLY)T=T.filter(t=>t.k.match(ONLY));
 if(!T.length)continue;await newPage();let n=0,fails=0;
 for(const t of T){if(count>=LIMIT)break;count++;const t0=Date.now();let r;
  try{if(t.na)r=NA(t.na);else{r=await attempt(t,false);
     if(r.st==='FAIL'||(r.st==='NT'&&!/setter|variable only|timeout with|not exercised|no visible opener|no visible change/.test(r.r))){const a=r;clean=false;r=await attempt(t,true);r.first=a.st+': '+a.r;r.method=2}
     if(r.st==='FAIL'&&fails++<300){r.shot=`shots/${TAG}_${t.k.replace(/[^0-9a-z]/gi,'_')}.png`;await pg.screenshot({path:r.shot}).catch(()=>{});clean=false}}}
  catch(e){r=NT('script error: '+e.message.split('\n')[0].slice(0,120));await newPage();}
  fs.appendFileSync(out,JSON.stringify({k:t.k,f:t.f.id,i:t.i,br:t.br,l:t.h.label,name:t.h.name,xy:[t.h.x,t.h.y,t.h.w,t.h.h],a:t.h.a.join(';').slice(0,160),...r,ms:Date.now()-t0,at:new Date().toISOString().slice(11,19)})+'\n');
  if(++n%300===0)await newPage();}
 console.log('done',TAG,SI,n)}
if(br)await br.close();})();
