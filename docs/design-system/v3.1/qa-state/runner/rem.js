const fs=require('fs'),r=require('./run_all.js');
for(const p of ['127-140442','127-245566']){
 const d=JSON.parse(fs.readFileSync(`data/${p}_R.json`));const res=new Map();
 for(const x of fs.readdirSync('results'))if(x.startsWith(p+'_R.'))for(const l of fs.readFileSync('results/'+x,'utf8').split('\n').filter(Boolean)){const o=JSON.parse(l);res.set(o.k,o)}
 const t=r.tests(d);const seen={};let miss=0,sm=0,dm=0,dup=0;const ks=new Set();let ex;
 for(const q of t){if(ks.has(q.k))dup++;ks.add(q.k);const o=res.get(q.k);if(!o){miss++;ex=ex||q}else if(o.sfp!==q.sfp){sm++;ex=ex||{q,o}}else if(o.dfp!==q.dfp){dm++;ex=ex||{q,o:{dfp:o.dfp,sfp:o.sfp,at:o.at}}}}
 console.log(p,t.length,'dupKeys',dup,'missing',miss,'sfp',sm,'dfp',dm,JSON.stringify(ex).slice(0,300))}
