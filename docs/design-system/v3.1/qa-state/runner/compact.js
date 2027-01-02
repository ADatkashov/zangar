// keep one result per check: the one that matches the current export, else the last seen
const fs=require('fs'),r=require('./run_all.js');
for(const p of ['127-102716','127-140442','127-202323','127-245566']){
 const d=JSON.parse(fs.readFileSync(`data/${p}_R.json`));const plan=new Map(r.tests(d).map(q=>[q.k,q]));const files=fs.readdirSync('results').filter(x=>x.startsWith(p+'_R.')&&x.endsWith('.jsonl'));
 const best=new Map();for(const x of files)for(const l of fs.readFileSync('results/'+x,'utf8').split('\n').filter(Boolean)){const o=JSON.parse(l),q=plan.get(o.k);const ok=q&&o.sfp===q.sfp&&o.dfp===q.dfp;const b=best.get(o.k);if(!b||ok||!b.ok)best.set(o.k,{ok,l,x})}
 for(const x of files)fs.writeFileSync('results/'+x,[...best.values()].filter(v=>v.x===x).map(v=>v.l+'\n').join(''));
 console.log(p,'plan',plan.size,'current',[...best].filter(([k,v])=>v.ok).length)}
