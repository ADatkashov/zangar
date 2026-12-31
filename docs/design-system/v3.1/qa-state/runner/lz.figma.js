const json=JSON.stringify(PAYLOAD).replace(/\^/g,'');
const b36=(v,w)=>v.toString(36).padStart(w,'0');const M=new Map();const z=[];let zl=0,i=0;const L=json.length;
const add=k=>{if(k+6<L){const key=json.substr(k,6);let l=M.get(key);if(!l)M.set(key,l=[]);l.push(k);if(l.length>12)l.shift()}};
while(i<L){let bl=0,bd=0;const l=M.get(json.substr(i,6));if(l)for(let t=l.length-1;t>=0;t--){const j=l[t];if(i-j>46000)break;let m=0;while(i+m<L&&m<1295&&json[j+m]===json[i+m])m++;if(m>bl){bl=m;bd=i-j}}
if(bl>=7){z.push('^'+b36(bd,3)+b36(bl,2));for(let k=i;k<i+bl;k++)add(k);i+=bl}else{z.push(json[i]);add(i);i++}}
const zz=z.join('');const bytes=s=>{let b=0;for(let i=0;i<s.length;i++){const c=s.charCodeAt(i);b+=c<128?1:c<2048?2:3}return b};
const N=45000;const chunks=Math.ceil(zz.length/N);const out=zz.slice(C*N,(C+1)*N);
const head='LZ|'+TAG+'|'+C+'|'+chunks+'|'+out.length+'|';
return head+out+'~'.repeat(Math.max(0,61500-bytes(head+out)));
