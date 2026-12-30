const {chromium}=require('playwright'),png=require('./png');
(async()=>{const br=await chromium.launch({proxy:{server:process.env.HTTPS_PROXY}});const p=await (await br.newContext({viewport:{width:600,height:1000}})).newPage();
const U=id=>{const d=id.replace(/:/g,'-');return `https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=${d}&starting-point-node-id=${d}&hide-ui=1&scaling=min-zoom`};
const cur=()=>(p.url().match(/[?&]node-id=([0-9-]+)/)||[])[1];
const shot=async()=>png(await p.screenshot({clip:{x:105,y:78,width:390,height:844}}));const mae=(a,b)=>{let t=0;for(let i=0;i<a.g.length;i++)t+=Math.abs(a.g[i]-b.g[i]);return (t/a.g.length).toFixed(2)};
const w=ms=>p.waitForTimeout(ms);const jump=async id=>{await p.evaluate(u=>{history.pushState({},'',u);dispatchEvent(new PopStateEvent('popstate'))},U(id))};
let t=Date.now();const T=m=>console.log(m,Date.now()-t,'ms');
await p.goto(U('127:141359'),{waitUntil:'domcontentloaded',timeout:90000});let prev;for(let i=0;i<60;i++){await w(600);const s=await p.screenshot();if(prev&&s.equals(prev)&&s.length>15000&&i>2)break;prev=s}T('load');
const A=await shot();await p.mouse.move(300,500);await p.mouse.wheel(0,133);await w(800);const B=await shot();console.log('scroll diff',mae(A,B));
t=Date.now();await jump('127:141826');await w(1000);await jump('127:141359');await w(1500);console.log('after popstate back, diff vs fresh',mae(A,await shot()));
for(const id of ['127:141826','127:140625']){await jump(id);await w(700)}
await p.keyboard.press('r');await w(1500);console.log('after r at',cur());await jump('127:141359');await w(1500);console.log('after R+jump diff',mae(A,await shot()),cur());
await br.close()})();
