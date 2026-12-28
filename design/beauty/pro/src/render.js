// Renders every screen/theme/state to ../png and rewrites the screen table of ../README.md.
// Usage: NODE_PATH=$(npm root -g) node render.js   (Playwright preinstalled; PNGs are palette-optimised by optimize.py)
const {chromium}=require('playwright'),path=require('path'),fs=require('fs'),cp=require('child_process');
(async()=>{
 const out=path.join(__dirname,'..','png');fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out,{recursive:true});
 const url='file://'+path.join(__dirname,'index.html');
 const b=await chromium.launch(),p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:2});
 const errors=[];p.on('pageerror',e=>errors.push(String(e)));
 await p.goto(url);
 const screens=await p.evaluate(()=>SCREENS.map(s=>({id:s.id,title:s.title,states:s.states,has:s.has,miss:s.miss,note:s.note||''})));
 const only=process.argv[2];
 let n=0;
 for(const s of screens){if(only&&!s.id.includes(only))continue;
  for(const st of ['default',...s.states])for(const t of ['light','dark']){
   await p.goto(`${url}?s=${s.id}&t=${t}&st=${st}`);await p.evaluate(()=>document.fonts.ready);
   const bad=await p.evaluate(()=>{const r=[],ph=document.querySelector('.phone');if(!ph)return['not rendered'];
    for(const el of ph.querySelectorAll('.body,.sheet,.calgrid')){const box=el.getBoundingClientRect();
     for(const c of el.children){const k=c.getBoundingClientRect();if(k.bottom>box.bottom+1||k.right>box.right+1||k.top<-1)r.push('overflow '+el.className+' > '+(c.className||c.tagName)+' by '+Math.round(Math.max(k.bottom-box.bottom,k.right-box.right)));}}
    for(const el of ph.querySelectorAll('.btn,.pill,.chip,.seg span,.t,.kpi b,.nav div,.price'))if(el.scrollWidth>el.clientWidth+1&&el.clientWidth>0&&!el.closest('.one'))r.push('clip '+el.textContent.slice(0,30));
    for(const el of ph.querySelectorAll('.chips'))if(el.scrollWidth>el.clientWidth+1)r.push('chips '+el.textContent.slice(0,30));
    for(const el of ph.querySelectorAll('.grow'))if(el.scrollHeight>el.clientHeight+2)r.push('grow overflow '+(el.scrollHeight-el.clientHeight));
    return r;});
   if(bad.length&&t==='light')console.log(s.id,st,bad.join(' | '));
   await p.locator('.phone').screenshot({path:path.join(out,`${s.id}--${st}--${t}.png`)});n++;}}
 await b.close();if(errors.length)console.log(errors.slice(0,5));
 cp.execFileSync('python3',[path.join(__dirname,'optimize.py'),out],{stdio:'inherit'});
 const readme=path.join(__dirname,'..','README.md');
 if(fs.existsSync(readme)&&!only){const L=s=>s.map(x=>'`'+x+'`').join(', ')||'—';
  const rows=screens.map(s=>`| \`${s.id}\` | ${s.title}${s.note?' — '+s.note:''} | ${['default',...s.states].join(', ')} | ${L(s.has)} | ${L(s.miss)} |`);
  const missing=[...new Set(screens.flatMap(s=>s.miss))].sort();
  const gen=`<!-- generated:start -->\n\n${screens.length} screens, ${n} PNG files.\n\n| Screen (file prefix) | Screen | States | Exists today | Missing |\n|---|---|---|---|---|\n${rows.join('\n')}\n\n## Missing backend (deduplicated)\n\n${missing.map(m=>'- `'+m+'`').join('\n')}\n\n<!-- generated:end -->`;
  fs.writeFileSync(readme,fs.readFileSync(readme,'utf8').replace(/<!-- generated:start -->[\s\S]*<!-- generated:end -->/,()=>gen));}
 console.log('rendered',n,'screens',screens.length);
})();
