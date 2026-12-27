// Node 22+, strictly loopback, no redirects or external dependencies.
import {createServer} from 'node:http';
import {readFileSync} from 'node:fs';
import {once} from 'node:events';

const [, , mode, size] = process.argv;
const smoke = mode === 'smoke';
const users = smoke ? 4 : Number(size);
if (!smoke && (!['catalog','orders','reconnect','recovery'].includes(mode) ||
    ![100,500,1000,5000].includes(users) || process.env.ISOLATED_LAB !== 'yes')) {
  throw Error('Expected isolated lab, supported mode and VU count');
}
let port = 8080;
let server;
if (smoke) {
  server = createServer((req,res) => {
    res.writeHead(req.url === '/api/v1/services' ? 200 : 404);
    res.end('[]');
  }).listen(0,'127.0.0.1');
  await once(server,'listening');
  port = server.address().port;
}
const fixtures = mode === 'orders' ? JSON.parse(readFileSync(process.env.FIXTURES,'utf8')) : [];
if (mode === 'orders' && fixtures.length !== users) throw Error('One isolated fixture per user required');
const durations = [];
let failures = 0;
async function request(path, token, body, key) {
  const headers = {'Content-Type':'application/json'};
  if (token) headers.Authorization = 'Bearer ' + token;
  if (key) headers['Idempotency-Key'] = key;
  const response = await fetch('http://127.0.0.1:' + port + '/api/v1/' + path, {
    method: body === undefined ? 'GET' : 'POST', headers, redirect:'error',
    signal:AbortSignal.timeout(5000), body:JSON.stringify(body)
  });
  const text = await response.text();
  if (!response.ok) throw Error('HTTP failure');
  return text ? JSON.parse(text) : null;
}
async function journey(i) {
  if (mode === 'reconnect') {
    const ws = new WebSocket('ws://127.0.0.1:8080/ws');
    try { await once(ws,'open',{signal:AbortSignal.timeout(5000)}); }
    finally { ws.close(); }
    return;
  }
  await request('services');
  if (mode !== 'orders') return;
  const f = fixtures[i];
  await request('booking-requests', f.consumer);
  const {id} = await request('booking-requests', f.consumer, f.booking, f.key);
  if (!/^[a-f0-9-]{36}$/.test(id)) throw Error('Invalid booking');
  const prefix = 'partner/booking-requests/' + id;
  await request(prefix+'/confirm',f.business,{});
  await request(prefix+'/assign',f.business,{specialistId:f.specialistId});
  await request('pro/jobs/'+id+'/accept',f.pro,{});
}
const rounds = mode === 'recovery' ? 30 : mode === 'orders' ? 1 : 3;
for (let r=0;r<rounds;r++) {
  const before = failures;
  await Promise.all(Array.from({length:users},async (_,i)=>{
    const start = performance.now();
    try { await journey(i); } catch { failures++; }
    durations.push(performance.now()-start);
  }));
  console.log(JSON.stringify({round:r+1,failed:failures-before}));
  if (mode === 'recovery') await new Promise(resolve=>setTimeout(resolve,1000));
}
server?.close();
durations.sort((a,b)=>a-b);
console.log(JSON.stringify({mode,users,journeys:durations.length,failures,p95ms:durations[Math.ceil(.95*durations.length)-1]}));
if (failures) process.exitCode=1;
