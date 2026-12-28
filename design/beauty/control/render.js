// Re-renders png/ from index.html: node render.js (global Playwright + Pillow).
const {chromium}=require(process.env.PLAYWRIGHT||'/opt/node-tools/node_modules/playwright');
const {execFileSync}=require('child_process'),fs=require('fs'),path=require('path');
const sizes={desktop:{viewport:{width:1440,height:900},deviceScaleFactor:1},phone:{viewport:{width:390,height:844},deviceScaleFactor:2}};
(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']}),url='file://'+path.join(__dirname,'index.html'),problems=[];
fs.rmSync(path.join(__dirname,'png'),{recursive:true,force:true});
for(const [form,opt] of Object.entries(sizes)){const p=await b.newPage(opt);fs.mkdirSync(path.join(__dirname,'png',form),{recursive:true});
  await p.goto(url);const screens=await p.evaluate(()=>window.SCREENS);
  for(const [id] of screens)for(const theme of ['light','dark']){await p.goto(`${url}?screen=${id}&theme=${theme}`);await p.evaluate(()=>document.fonts.ready);
    const o=await p.evaluate(()=>{const c=document.querySelector('.content'),w=innerWidth,out=[];
      for(const e of document.querySelectorAll('.content *,.mtop *,.mnav *,header.top *,.dialog *')){const r=e.getBoundingClientRect();if(r.width&&r.right>w+1&&!e.closest('.tabs'))out.push(e.tagName+'.'+e.className+' '+Math.round(r.right));}
      return {x:out.slice(0,3),y:c.scrollHeight-c.clientHeight}});
    if(o.x.length)problems.push(`${form} ${id} overflow-x ${o.x}`);
    if(form==='desktop'&&theme==='light'&&o.y>0)problems.push(`${form} ${id} cut ${o.y}px`);
    await p.screenshot({path:path.join(__dirname,'png',form,`${id}-${theme}.png`)});}
  await p.close();}
await b.close();
execFileSync('python3',['-I','-c',"import sys,pathlib\nfrom PIL import Image\nfor f in pathlib.Path(sys.argv[1]).rglob('*.png'):\n    Image.open(f).convert('RGB').quantize(256,method=Image.Quantize.MAXCOVERAGE,dither=Image.Dither.NONE).save(f,optimize=True)",path.join(__dirname,'png')]);
console.log(problems.join('\n')||'no layout problems');})();
