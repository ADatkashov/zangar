// Test only. Ephemeral loopback issuer and synthetic fixture builder.
import {generateKeyPairSync, randomUUID, sign} from 'node:crypto';
import {createServer} from 'node:http';
import {writeFileSync,readFileSync} from 'node:fs';
import {once} from 'node:events';
if (process.env.ISOLATED_LAB !== 'yes' || !process.env.LAB) throw Error('Start with lab.sh');
const {privateKey,publicKey}=generateKeyPairSync('rsa',{modulusLength:2048});
const kid=randomUUID();
const key={...publicKey.export({format:'jwk'}),kid,alg:'RS256',use:'sig'};
const fixtureDir=process.env.LAB;
const server=createServer((request,response)=>{
  if(request.url!='/jwks')return response.writeHead(404).end();
  response.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({keys:[key]}));
}).listen(0,'127.0.0.1');
await once(server,'listening');
const iss='http://127.0.0.1:'+server.address().port;
writeFileSync(fixtureDir+'/issuer',iss);
const encode=x=>Buffer.from(JSON.stringify(x)).toString('base64url');
// Metrics have their own audience and client (MetricsSecurityConfig); API tokens cannot read them.
function audience(role){
 if(role==='metrics-reader')return {aud:['zangar-metrics'],azp:'zangar-metrics'};
 return {aud:['zangar-api','zangar-control-api'],azp:role==='consumer'?'zangar-client':'local-lab'};
}
function token(role,sub){
 const jwt=encode({alg:'RS256',kid})+'.'+encode({iss,sub,roles:[role],...audience(role),typ:'Bearer',exp:Math.floor(Date.now()/1000)+1200});
 return jwt+'.'+sign('RSA-SHA256',Buffer.from(jwt),privateKey).toString('base64url');
}
const ctl=token('control','lab-control');
const metrics=token('metrics-reader','lab-monitor');
const port=Number(process.env.LAB_PORT);
if (!Number.isInteger(port) || port<1024 || port>65535) throw Error('Invalid lab port');
const origin='http://127.0.0.1:'+port;
async function post(path,bearer,body){
 const response=await fetch(origin+'/api/v1/'+path,{method:'POST',redirect:'error',headers:{'Content-Type':'application/json',Authorization:'Bearer '+bearer},body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
 if(!response.ok)throw Error('Fixture HTTP '+response.status+' '+path.split('/').at(-1));
 return (await response.json()).id;
}
async function seed(){
 const teams=[];
 const slot=new Date(Date.now()+2*86400000).toISOString().slice(0,10)+'T10:00:00+05:00';
 for(let i=0;i<100;i++){
  const biz='lab-biz-'+i, master='lab-pro-'+i;
  const business=token('business',biz);
  const id=await post('control/partners',ctl,{name:'Lab team '+i,memberSubject:biz});
  const specialistId=await post('control/partners/'+id+'/specialists',ctl,{name:'Lab specialist '+i,memberSubject:master});
  const serviceId=await post('partner/services',business,{city:'almaty',categoryId:'3f1c0001-0000-4000-8000-000000000004',title:'Сантехник '+i,summary:'Тестовый заказ',priceFrom:8000,masterName:'Мастер',included:['Диагностика'],workStart:'09:00',workEnd:'13:00',slotMinutes:60});
  teams.push({business,consumer:token('consumer','lab-client-'+i),pro:token('pro',master),specialistId,key:randomUUID(),booking:{serviceId,slot,street:'Test',apartment:'1',note:'lab'}});
 }
 writeFileSync(fixtureDir+'/fixtures.json',JSON.stringify(teams),{mode:0o600});
 for(const n of [500,1000,5000]){
  const accounts=Array.from({length:n},(_,i)=>({consumer:teams[i % teams.length].consumer}));
  writeFileSync(fixtureDir+'/accounts-'+n+'.json',JSON.stringify(accounts),{mode:0o600});
 }
 writeFileSync(fixtureDir+'/ready','ok');
}
process.once('SIGUSR2',()=>seed().catch(e=>{console.log(e.message);process.exit(1)}));
let waiting=false;
const stats={};
setInterval(async()=>{
 if(waiting)return;
 waiting=true;
 try{
  const stage=readFileSync(fixtureDir+'/stage','utf8').trim();
 if(!/^[a-z0-9-]+$/.test(stage)) return;
 const sample=stats[stage] ??= {samples:0,missed:0,maxActive:null,maxPending:null};
 sample.missed++;
 const res=await fetch(origin+'/actuator/prometheus',{redirect:'error',headers:{Authorization:'Bearer '+metrics},signal:AbortSignal.timeout(1500)});
  if(res.ok){
   const text=await res.text();
   let pending=null, active=null;
   for (const line of text.split('\n')) {
    if(line.startsWith('hikaricp_connections_pending{'))pending=Number(line.split(' ')[1]);
    if(line.startsWith('hikaricp_connections_active{'))active=Number(line.split(' ')[1]);
   }
   if(Number.isFinite(pending) && Number.isFinite(active)){
    sample.samples++;
    sample.missed--;
    sample.maxPending=Math.max(sample.maxPending??0,pending);
    sample.maxActive=Math.max(sample.maxActive??0,active);
   }
  }
 }catch{}finally{
  writeFileSync(fixtureDir+'/metrics',JSON.stringify(stats));
  waiting=false;
 }
},1000);
