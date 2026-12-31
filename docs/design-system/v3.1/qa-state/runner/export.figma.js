// Read-only hotspot + fingerprint export. Paste into mcp__Figma__use_figma (fileKey 7kPoFF8gwuCOJSOe2rkZzU),
// set PID (page), V (R|D|K|E|KD|ED), C (chunk, 0-based; header 'LZ|page#V|C|chunks|' tells how many).
// The large result is saved to a tool-results file; `python3 decode.py` turns it into data/<page>_<V>.json.
// Control is too big for one run: set A,B to slice top-level frames of the variant (B=0 means BFS from flows).
const PID='127:140442',V='R',C=0,A=0,B=0;
figma.skipInvisibleInstanceChildren=false;const p=await figma.getNodeByIdAsync(PID);await figma.setCurrentPageAsync(p);
const sid=s=>String(s).replace('VariableID:','');
const ex=c=>{if(!c)return'';if(c.type==='VARIABLE_ALIAS')return sid((c.value||c).id);const v=c.value;if(typeof v!=='object')return String(v);if(v.type==='VARIABLE_ALIAS')return sid(v.id);if(v.expressionFunction)return v.expressionFunction.slice(0,3)+'('+v.expressionArguments.map(ex).join(',')+')';return JSON.stringify(v)};
const flat=(as,c,o)=>{for(const a of as||[]){if(!a)continue;if(a.type==='CONDITIONAL'){for(const b of a.conditionalBlocks){const k=b.condition?ex(b.condition):'else';flat(b.actions,c?c+'&'+k:k,o)}}else o.push([c,a])}return o};
const R=Math.round;const vr=n=>{const d=/dark|т[её]мн/i.test(n);return /\bKK\b/.test(n)?(d?'KD':'K'):/\bEN\b/.test(n)?(d?'ED':'E'):d?'D':'R'};
const hs=s=>{let x=0x811c9dc5;for(let i=0;i<s.length;i++){x^=s.charCodeAt(i);x=Math.imul(x,16777619)}return (x>>>0).toString(36)};
const fpr=f=>{const fb=f.absoluteBoundingBox;let s=JSON.stringify(f.explicitVariableModes||{});const w=n=>{const b=n.absoluteBoundingBox;s+=n.type[0]+(n.visible?1:0)+(b?[R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height)]:'');if(n.type==='TEXT')s+=n.characters;for(const k of ['fills','strokes'])if(Array.isArray(n[k]))for(const q of n[k])if(q.visible!==false)s+=q.type+(q.color?[q.color.r,q.color.g,q.color.b].map(v=>R(v*255)):'')+(q.boundVariables&&q.boundVariables.color?q.boundVariables.color.id:'');if(n.boundVariables&&n.boundVariables.visible)s+=n.boundVariables.visible.id;if(n.reactions&&n.reactions.length)s+=JSON.stringify(n.reactions);if('children' in n)for(const c of n.children)w(c)};w(f);return hs(s)};
const flows=p.flowStartingPoints.map(f=>[f.nodeId,f.name,vr(f.name)]);
let q;if(B){const all=[];const walk=(n,sn)=>{for(const c of n.children){if(c.type==='SECTION')walk(c,c.name);else if(c.type==='FRAME'&&vr(sn)===V)all.push(c.id)}};walk(p,'');q=all.slice(A,B)}else q=flows.filter(f=>f[2]===V).map(f=>f[0]);
const seen=new Set(q),frames=[];
for(let i=0;i<q.length;i++){const f=await figma.getNodeByIdAsync(q[i]);if(!f||!f.absoluteBoundingBox)continue;const fb=f.absoluteBoundingBox,H=[],SC=[];
const fixed=new Set(f.numberOfFixedChildren?f.children.slice(-f.numberOfFixedChildren).map(c=>c.id):[]);
const visit=(n,fx,clip,sc,hid)=>{const b=n.absoluteBoundingBox;if(!b)return;fx=fx||fixed.has(n.id);
if(!n.visible){const bv=n.boundVariables&&n.boundVariables.visible;hid=hid||(bv?sid(bv.id):'1')}
const rs=n.reactions;const x=Math.max(b.x,clip.x),y=Math.max(b.y,clip.y),x2=Math.min(b.x+b.width,clip.x2),y2=Math.min(b.y+b.height,clip.y2);
const scr=n!==f&&n.overflowDirection&&n.overflowDirection!=='NONE';const nc=n!==f&&n.clipsContent&&!scr?{x,y,x2,y2}:clip;
if(rs&&rs.length){const bvv=n.boundVariables&&n.boundVariables.visible;let lb=n.type==='TEXT'?n.characters:'';if(!lb&&n.findOne){const t=n.findOne(t=>t.type==='TEXT'&&t.visible);if(t)lb=t.characters}
for(const r of rs){const tr=r.trigger||{};const acts=flat(r.actions||(r.action?[r.action]:[]),'',[]).map(([c,a])=>{let s;if(a.type==='SET_VARIABLE')s='V:'+sid(a.variableId)+'='+ex(a.variableValue);else if(a.type==='NODE'){const nv=a.navigation,d=a.destinationId||'';if(!B&&d&&nv!=='CHANGE_TO'&&!seen.has(d)){seen.add(d);q.push(d)}const o=a.overlayRelativePosition;s=(nv==='NAVIGATE'?'N':nv==='OVERLAY'?'O':nv==='SWAP'?'W':nv==='CHANGE_TO'?'C':'S')+':'+d+(o&&nv==='OVERLAY'&&(o.x||o.y)?'@'+R(o.x)+','+R(o.y):'')}else s=a.type==='BACK'?'B':a.type==='CLOSE'?'X':a.type;return c?'?'+c+'?'+s:s});
H.push([R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),tr.type==='ON_CLICK'?'c':tr.type==='AFTER_TIMEOUT'?'t'+tr.timeout:tr.type,acts.join(';'),fx?1:0,hid||((x2-x<3||y2-y<3)?'clip':bvv?'~'+sid(bvv.id):''),sc.join('.'),n.name.slice(0,14),lb.slice(0,20).replace(/\n/g,' ')].join('^'))}}
if('children' in n){let s2=sc;if(scr){SC.push([R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),n.overflowDirection[0]]);s2=[...sc,SC.length-1]}for(const c of n.children)visit(c,fx,nc,s2,hid)}};
visit(f,false,{x:-1e9,y:-1e9,x2:1e9,y2:1e9},[],'');
let s=f.parent;const sec=[];while(s&&s.type==='SECTION'){sec.unshift(s.name);s=s.parent}
const o=[f.id,f.name.slice(0,50),sec.join('/').slice(0,40),R(f.width),R(f.height),(f.overflowDirection||'N')[0],H.join('\n'),SC];
if(f.overlayPositionType)o.push(f.overlayPositionType,f.overlayBackgroundInteraction==='CLOSE_ON_CLICK_OUTSIDE'?1:0);o.push(fpr(f));frames.push(o)}
const json=JSON.stringify({flows,frames,dead:{}});
const b36=(v,w)=>v.toString(36).padStart(w,'0');const M=new Map(),z=[],L=json.length;let i=0;
const add=k=>{if(k+6<L){const key=json.substr(k,6);let l=M.get(key);if(!l)M.set(key,l=[]);l.push(k);if(l.length>12)l.shift()}};
while(i<L){let bl=0,bd=0;const l=M.get(json.substr(i,6));if(l)for(let t=l.length-1;t>=0;t--){const j=l[t];if(i-j>46000)break;let m=0;while(i+m<L&&m<1295&&json[j+m]===json[i+m])m++;if(m>bl){bl=m;bd=i-j}}
if(bl>=7){z.push('§'+b36(bd,3)+b36(bl,2));for(let k=i;k<i+bl;k++)add(k);i+=bl}else{z.push(json[i]==='§'?'S':json[i]);add(i);i++}}
const zz=z.join('');const bytes=s=>{let b=0;for(let k=0;k<s.length;k++){const c=s.charCodeAt(k);b+=c<128?1:c<2048?2:c>=0xd800&&c<0xe000?2:3}return b};
const N=50000,chunks=Math.ceil(zz.length/N),out=zz.slice(C*N,(C+1)*N);
const body='LZ|'+PID+'#'+V+(B?A:'')+'|'+C+'|'+chunks+'|'+out.length+'|'+L+'|'+out;const bb=bytes(body);if(bb>62500)return 'TOOBIG '+bb+' chunks '+chunks;
return body+'~'.repeat(Math.max(0,61000-bb));
