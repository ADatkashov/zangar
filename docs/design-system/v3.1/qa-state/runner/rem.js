const fs=require('fs'),r=require('./run_all.js');
for(const p of ['127-102716','127-140442','127-202323']){
 const d=JSON.parse(fs.readFileSync(`data/${p}_R.json`));const res=new Map();
 for(const x of fs.readdirSync('results'))if(x.startsWith(p+'_R.')&&x.endsWith('.jsonl'))for(const l of fs.readFileSync('results/'+x,'utf8').split('\n').filter(Boolean)){const o=JSON.parse(l);res.set(o.k,o)}
 let miss=0,sm=0,dm=0,ex;for(const q of r.tests(d)){const o=res.get(q.k);if(!o){miss++;ex=ex||q}else if(o.sfp!==q.sfp){sm++}else if(o.dfp!==q.dfp){dm++}}
 console.log(p,'missing',miss,'sfp',sm,'dfp',dm,JSON.stringify(ex).slice(0,200))}
