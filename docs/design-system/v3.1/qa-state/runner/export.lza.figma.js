// Read-only LZA export (hotspots + fingerprints) for Client, Business, Pro. Run via use_figma on file 7kPoFF8gwuCOJSOe2rkZzU.
// PID page; V = R|D|K|KD|E|ED; C = chunk (header: LZA|page#V|A|C|chunks|len|json_len|frames/total|ms|, rerun with C=1.. if chunks>1).
// Business 127:140442, Pro 127:202323: M='bfs', A=0, B=9999.
// Client 127:102716: M='client', two runs: A=0,B=430 then A=430,B=9999.
// Control 127:245566: use export.lza.control.figma.js. Then: python3 -I decode_all.py
const PID='127:140442',V='R',A=0,B=9999,M='bfs',C=0;
figma.skipInvisibleInstanceChildren=false;const p=await figma.getNodeByIdAsync(PID);await figma.setCurrentPageAsync(p);
const K=M==='ctl',R=Math.round,sid=s=>String(s).replace('VariableID:','');
const ex=c=>{if(!c)return'';if(c.type==='VARIABLE_ALIAS')return sid((c.value||c).id);const v=c.value;if(typeof v!=='object')return String(v);if(v.type==='VARIABLE_ALIAS')return sid(v.id);if(v.expressionFunction)return v.expressionFunction.slice(0,3)+'('+v.expressionArguments.map(ex).join(',')+')';return JSON.stringify(v)};
const flat=(as,c,o)=>{for(const a of as||[]){if(!a)continue;if(a.type==='CONDITIONAL')for(const b of a.conditionalBlocks){const k=b.condition?ex(b.condition):'else';flat(b.actions,c?c+'&'+k:k,o)}else o.push([c,a])}return o};
const vr=n=>{const d=/dark|т[её]мн/i.test(n);return /\bKK\b/i.test(n)?(d?'KD':'K'):/\bEN\b/i.test(n)?(d?'ED':'E'):d?'D':'R'};
const hs=s=>{let x=0x811c9dc5;for(let i=0;i<s.length;i++){x^=s.charCodeAt(i);x=Math.imul(x,16777619)}return (x>>>0).toString(36)};
const fpr=f=>{const fb=f.absoluteBoundingBox;let s=[JSON.stringify(f.explicitVariableModes||{})];const w=n=>{const b=n.absoluteBoundingBox;s.push(n.type[0]+(n.visible?1:0)+(b?[R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height)]:''));if(K&&!n.visible)return;if(n.type==='TEXT')s.push(n.characters);for(const k of ['fills','strokes']){const l=n[k];if(Array.isArray(l))for(const q of l)if(q.visible!==false)s.push(q.type+(q.color?[q.color.r,q.color.g,q.color.b].map(v=>R(v*255)):'')+(q.boundVariables&&q.boundVariables.color?q.boundVariables.color.id:''))}const bv=n.boundVariables;if(!K&&bv&&bv.visible)s.push(bv.visible.id);const rs=n.reactions;if(rs&&rs.length)s.push(JSON.stringify(rs));if('children' in n)for(const c of n.children)w(c)};w(f);return hs(s.join(''))};
const flows=p.flowStartingPoints.map(f=>[f.nodeId,f.name,vr(f.name)]),own=flows.filter(f=>f[2]===V).map(f=>f[0]);
let q=own,total=0;if(M!=='bfs'){const all=[];const walk=(n,sn)=>{for(const c of n.children){if(c.type==='SECTION')walk(c,c.name);else if(c.type==='FRAME'&&vr(sn)===V&&(!K||sn.startsWith('Адаптив')===(A>=1000)))all.push(c.id)}};walk(p,'');const ev=K?all:[...new Set([...own,...all])];total=ev.length;q=K&&A>=1000?ev:ev.slice(A,B);var seen=new Set(ev)}else var seen=new Set(q);
const bfs=M==='bfs'||(!K&&B>=total),lines=[],LM=new Map(),frames=[],t0=Date.now();
for(let i=0;i<q.length;i++){const f=await figma.getNodeByIdAsync(q[i]);if(!f||!f.absoluteBoundingBox)continue;const fb=f.absoluteBoundingBox,H=[],SC=[];
const fx0=new Set(f.numberOfFixedChildren?f.children.slice(-f.numberOfFixedChildren).map(c=>c.id):[]);
const visit=(n,fx,cl,sc,hid)=>{const bv=n.boundVariables&&n.boundVariables.visible;if(!n.visible){if(K&&!bv)return;hid=hid||(bv?sid(bv.id):'1')}const b=n.absoluteBoundingBox;if(!b)return;fx=fx||fx0.has(n.id);
const rs=n.reactions,x=Math.max(b.x,cl.x),y=Math.max(b.y,cl.y),x2=Math.min(b.x+b.width,cl.x2),y2=Math.min(b.y+b.height,cl.y2);
const scr=n!==f&&n.overflowDirection&&n.overflowDirection!=='NONE',nc=n!==f&&n.clipsContent&&!scr?{x,y,x2,y2}:cl;
if(rs&&rs.length){let lb=n.type==='TEXT'?n.characters:'';if(!lb&&n.findOne){const t=n.findOne(t=>t.type==='TEXT'&&t.visible);if(t)lb=t.characters}
for(const r of rs){const tr=r.trigger||{};const acts=flat(r.actions||(r.action?[r.action]:[]),'',[]).map(([c,a])=>{let s;if(a.type==='SET_VARIABLE')s='V:'+sid(a.variableId)+'='+ex(a.variableValue);else if(a.type==='NODE'){const nv=a.navigation,d=a.destinationId||'';if(bfs&&d&&nv!=='CHANGE_TO'&&!seen.has(d)){seen.add(d);q.push(d)}const o=a.overlayRelativePosition;s=(nv==='NAVIGATE'?'N':nv==='OVERLAY'?'O':nv==='SWAP'?'W':nv==='CHANGE_TO'?'C':'S')+':'+d+(o&&nv==='OVERLAY'&&(o.x||o.y)?'@'+R(o.x)+','+R(o.y):'')}else s=a.type==='BACK'?'B':a.type==='CLOSE'?'X':a.type;return c?'?'+c+'?'+s:s});
const l=[R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),tr.type==='ON_CLICK'?'c':tr.type==='AFTER_TIMEOUT'?'t'+tr.timeout:tr.type,acts.join(';'),fx?1:0,hid||((x2-x<3||y2-y<3)?'clip':bv?'~'+sid(bv.id):''),sc.join('.'),n.name.slice(0,14),lb.slice(0,20).replace(/\n/g,' ')].join('^');let k=LM.get(l);if(k===undefined){k=lines.length;lines.push(l);LM.set(l,k)}H.push(k.toString(36))}}
if('children' in n){let s2=sc;if(scr){SC.push([R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),n.overflowDirection[0]]);s2=[...sc,SC.length-1]}for(const c of n.children)visit(c,fx,nc,s2,hid)}};
visit(f,false,{x:-1e9,y:-1e9,x2:1e9,y2:1e9},[],'');
let s=f.parent;const sec=[];while(s&&s.type==='SECTION'){sec.unshift(s.name);s=s.parent}
const o=[f.id,f.name.slice(0,50),sec.join('/').slice(0,40),R(f.width),R(f.height),(f.overflowDirection||'N')[0],H.join('.'),SC];
if(f.overlayPositionType)o.push(f.overlayPositionType,f.overlayBackgroundInteraction==='CLOSE_ON_CLICK_OUTSIDE'?1:0);o.push(fpr(f));frames.push(o)}
const json=JSON.stringify({flows,lines,frames});
const b36=(v,w)=>v.toString(36).padStart(w,'0'),D=new Map(),z=[],L=json.length;let i=0;
const add=k=>{if(k+6<L){const key=json.substr(k,6);let l=D.get(key);if(!l)D.set(key,l=[]);l.push(k);if(l.length>8)l.shift()}};
while(i<L){let bl=0,bd=0;const l=D.get(json.substr(i,6));if(l)for(let t=l.length-1;t>=0;t--){const j=l[t];if(i-j>46000)break;let m=0;while(i+m<L&&m<1295&&json[j+m]===json[i+m])m++;if(m>bl){bl=m;bd=i-j}}
if(bl>=7){z.push('§'+b36(bd,3)+b36(bl,2));for(let k=i;k<i+bl;k++)add(k);i+=bl}else{z.push(json[i]==='§'?'S':json[i]);add(i);i++}}
const zz=z.join(''),N=48000,out=zz.slice(C*N,(C+1)*N);let bb=0;for(let k=0;k<out.length;k++){const c=out.charCodeAt(k);bb+=c<128?1:c<2048?2:3}
const head='LZA|'+PID+'#'+V+'|'+A+'|'+C+'|'+Math.ceil(zz.length/N)+'|'+out.length+'|'+L+'|'+frames.length+'/'+total+'|'+(Date.now()-t0)+'|';
if(bb>61000)return 'TOOBIG '+bb+' '+head;return head+out+'~'.repeat(Math.max(0,61000-bb));
