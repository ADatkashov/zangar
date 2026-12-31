const PID='__PID__', V='__V__', C=__C__;
figma.skipInvisibleInstanceChildren=false;
const p=await figma.getNodeByIdAsync(PID); await figma.setCurrentPageAsync(p);
const variant=n=>/dark|т[её]мн/i.test(n)?'D':/\bKK\b/.test(n)?'K':/\bEN\b/.test(n)?'E':'R';
const flows=p.flowStartingPoints.map(f=>[f.nodeId,f.name,variant(f.name)]);
const sid=s=>String(s).replace('VariableID:','V');
const expr=c=>{if(!c)return'';if(c.type==='VARIABLE_ALIAS')return sid(c.id);const v=c.value;if(v===undefined)return'';if(typeof v!=='object'||v===null)return JSON.stringify(v);if(v.type==='VARIABLE_ALIAS')return sid(v.id);if(v.expressionFunction)return v.expressionFunction.slice(0,6)+'('+v.expressionArguments.map(expr).join(',')+')';return JSON.stringify(v)};
const flat=(acts,c,out)=>{for(const a of acts||[]){if(!a)continue;if(a.type==='CONDITIONAL'){for(const bl of a.conditionalBlocks){const k=bl.condition?expr(bl.condition):'else';flat(bl.actions,c?c+'&'+k:k,out)}}else if(a.type==='SET_VARIABLE')out.push([c,'V',sid(a.variableId),expr(a.variableValue)]);else if(a.type==='NODE'){const r=a.overlayRelativePosition;out.push([c,a.navigation[0]==='S'?(a.navigation==='SWAP'?'S':'P'):a.navigation[0],a.destinationId||'',r?Math.round(r.x)+','+Math.round(r.y):''])}else out.push([c,a.type==='BACK'?'B':a.type==='CLOSE'?'X':a.type==='URL'?'U':a.type])}return out};
const R=Math.round;const has=n=>'reactions' in n&&n.reactions&&n.reactions.length>0;
const DEAD=/button|btn|chip|tab|link|row|item|cell|toggle|switch|check|radio|card|filter|segment|back|close|nav|menu|action|header|tile|stepper|select|upload|attach|bell|fab/i;
const seen=new Set(flows.filter(f=>f[2]===V).map(f=>f[0]));const q=[...seen];const frames=[];
for(let qi=0;qi<q.length;qi++){const id=q[qi];const f=await figma.getNodeByIdAsync(id);if(!f||!f.absoluteBoundingBox)continue;const fb=f.absoluteBoundingBox;const H=[],D=[],SC=[];
const fixedIds=new Set();if(f.numberOfFixedChildren)f.children.slice(f.children.length-f.numberOfFixedChildren).forEach(c=>fixedIds.add(c.id));
const visit=(n,anc,fixed,clip,sc,hid)=>{const b=n.absoluteBoundingBox;if(!b)return false;const fx=fixed||fixedIds.has(n.id);
if(!n.visible){const bv=n.boundVariables&&n.boundVariables.visible;hid=hid||(bv?sid(bv.id):'1')}else if(n.boundVariables&&n.boundVariables.visible&&!hid){}
const mine=has(n);let sub=false;const mark=D.length;const x=Math.max(b.x,clip.x),y=Math.max(b.y,clip.y),x2=Math.min(b.x+b.width,clip.x2),y2=Math.min(b.y+b.height,clip.y2);
let nc=clip;if(n!==f&&n.clipsContent&&!(n.overflowDirection&&n.overflowDirection!=='NONE'))nc={x,y,x2,y2};
const lab=()=>{if(n.type==='TEXT')return n.characters.slice(0,24);if(!n.findOne)return'';const t=n.findOne(t=>t.type==='TEXT'&&t.visible);return t?t.characters.slice(0,24):''};
if(mine)for(const r of n.reactions){const tr=r.trigger||{};const fl=flat(r.actions||(r.action?[r.action]:[]),'',[]);for(const e of fl)if((e[1]==='N'||e[1]==='O'||e[1]==='S')&&e[2]&&!seen.has(e[2])){seen.add(e[2]);q.push(e[2])}
const t=tr.type==='ON_CLICK'?'c':tr.type==='AFTER_TIMEOUT'?'t'+tr.timeout:tr.type==='ON_DRAG'?'d':tr.type==='ON_PRESS'?'p':tr.type==='ON_HOVER'?'h':String(tr.type);
const bvv=n.boundVariables&&n.boundVariables.visible;
H.push([n.id,n.name.slice(0,24),R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),t,fl,fx?1:0,lab(),hid||((x2-x<3||y2-y<3)?'clip':bvv?'?'+sid(bvv.id):''),sc.join('.')])}
if('children' in n){let s2=sc;if(n!==f&&n.overflowDirection&&n.overflowDirection!=='NONE'){SC.push([R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),n.overflowDirection[0]]);s2=[...sc,SC.length-1]}for(const c of n.children){if(visit(c,anc||mine,fx,nc,s2,hid))sub=true}}
if(n!==f&&!mine&&!anc&&!sub&&!hid&&(n.type==='INSTANCE'||n.type==='FRAME')&&DEAD.test(n.name)&&b.width<=fb.width&&b.height<=(PID==='127:245566'?100:160)&&b.width>=16&&b.height>=16&&x2-x>4&&y2-y>4){D.length=mark;D.push([n.id,n.name.slice(0,24),R(b.x-fb.x),R(b.y-fb.y),R(b.width),R(b.height),lab()])}
return mine||sub};
visit(f,false,false,{x:-1e9,y:-1e9,x2:1e9,y2:1e9},[],'');
let s=f.parent;const sec=[];while(s&&s.type==='SECTION'){sec.unshift(s.name);s=s.parent}
const o={id:f.id,n:f.name.slice(0,60),s:sec.join('/').slice(0,48),w:R(f.width),h:R(f.height),ov:(f.overflowDirection||'N')[0],H,D,SC};
if(f.overlayPositionType){o.op=f.overlayPositionType;o.ob=f.overlayBackgroundInteraction==='CLOSE_ON_CLICK_OUTSIDE'?1:0}
frames.push(o)}
const PAYLOAD={flows,frames},TAG=PID+'#'+V;
const json=JSON.stringify(PAYLOAD).replace(/\^/g,'');
const b36=(v,w)=>v.toString(36).padStart(w,'0');const M=new Map();const z=[];let zl=0,i=0;const L=json.length;
const add=k=>{if(k+6<L){const key=json.substr(k,6);let l=M.get(key);if(!l)M.set(key,l=[]);l.push(k);if(l.length>12)l.shift()}};
while(i<L){let bl=0,bd=0;const l=M.get(json.substr(i,6));if(l)for(let t=l.length-1;t>=0;t--){const j=l[t];if(i-j>46000)break;let m=0;while(i+m<L&&m<1295&&json[j+m]===json[i+m])m++;if(m>bl){bl=m;bd=i-j}}
if(bl>=7){z.push('^'+b36(bd,3)+b36(bl,2));for(let k=i;k<i+bl;k++)add(k);i+=bl}else{z.push(json[i]);add(i);i++}}
const zz=z.join('');const bytes=s=>{let b=0;for(let i=0;i<s.length;i++){const c=s.charCodeAt(i);b+=c<128?1:c<2048?2:3}return b};
const N=__N__;const chunks=Math.ceil(zz.length/N);const out=zz.slice(C*N,(C+1)*N);
const head='LZ|'+TAG+'|'+C+'|'+chunks+'|'+out.length+'|';
return head+out+'~'.repeat(Math.max(0,__N__+2000-bytes(head+out)));
