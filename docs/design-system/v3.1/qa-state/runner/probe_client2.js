// node probe_client.js <frame> <x> <y> <out.png> [wheelDy]
const {chromium}=require('playwright');const [,,id,x,y,out,dy]=process.argv;
(async()=>{const br=await chromium.launch({proxy:{server:process.env.HTTPS_PROXY}});const pg=await (await br.newContext({viewport:{width:600,height:1000}})).newPage();
const d=id.replace(/:/g,'-');await pg.goto(`https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=${d}&starting-point-node-id=${d}&hide-ui=1&scaling=min-zoom`,{waitUntil:'domcontentloaded',timeout:90000});
await pg.waitForTimeout(20000);const ox=105,oy=78;
if(dy){await pg.mouse.move(ox+195,oy+400);await pg.mouse.wheel(0,+dy);await pg.waitForTimeout(2000);await pg.screenshot({path:'scrolled_'+out})}
if(+x){await pg.mouse.click(ox+ +x,oy+ +y);await pg.waitForTimeout(12000)}
await pg.screenshot({path:out});console.log(pg.url().match(/node-id=([^&]+)/)[1]);await br.close()})();
