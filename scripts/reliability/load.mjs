// Node 22+, strictly loopback, no redirects or external dependencies.
import {createServer} from 'node:http';
import {readFileSync} from 'node:fs';
import {once} from 'node:events';

const [, , mode, size] = process.argv;
const smoke = mode === 'smoke';
const users = smoke ? 4 : Number(size);
if (!smoke && (!['catalog','signed-reconnect','signed-catalog','orders','reconnect','recovery'].includes(mode) ||
    ![100,500,1000,5000].includes(users) || process.env.ISOLATED_LAB !== 'yes')) {
  throw Error('Expected isolated lab, supported mode and VU count');
}
let port = Number(process.env.LAB_PORT || 8080);
if (!Number.isInteger(port) || port < 1024 || port > 65535) throw Error('Invalid lab port');
let server;
if (smoke) {
  server = createServer((req,res) => {
    res.writeHead(req.url === '/api/v1/services' ? 200 : 404);
    res.end('[]');
  }).listen(0,'127.0.0.1');
  await once(server,'listening');
  port = server.address().port;
}
const signed = mode === 'signed-reconnect' || mode === 'orders' || mode === 'signed-catalog' ||
  (mode === 'recovery' && Boolean(process.env.FIXTURES));
const fixtures = signed ? JSON.parse(readFileSync(process.env.FIXTURES,'utf8')) : [];
if (signed && (!Array.isArray(fixtures) || fixtures.length !== users || fixtures.some(f => !f.consumer))) throw Error('One isolated fixture per user required');
const durations = [];
const successful = [];
const errors = {};
const percentile = samples => samples.length ?
  samples.sort((a,b)=>a-b)[Math.ceil(.95*samples.length)-1] : null;
let failures = 0;
class RequestFailure extends Error {}
async function request(stage, path, token, body, key) {
  try {
    return await execute(path, token, body, key);
  } catch (error) {
    const category = error instanceof RequestFailure ? error.message :
      error.name === 'TimeoutError' ? 'timeout' :
      error instanceof SyntaxError ? 'invalid_json' : 'transport';
    throw new RequestFailure(stage + '.' + category);
  }
}
async function execute(path, token, body, key) {
  const headers = {'Content-Type':'application/json'};
  if (token) headers.Authorization = 'Bearer ' + token;
  if (key) headers['Idempotency-Key'] = key;
  const response = await fetch('http://127.0.0.1:' + port + '/api/v1/' + path, {
    method: body === undefined ? 'GET' : 'POST', headers, redirect:'error',
    signal:AbortSignal.timeout(5000), body:JSON.stringify(body)
  });
  const text = await response.text();
  if (!response.ok) throw new RequestFailure(String(response.status));
  return text ? JSON.parse(text) : null;
}
// Probe the existing STOMP contract. No business messages or destinations from fixtures.
async function subscribe(token) {
  const ws = new WebSocket('ws://127.0.0.1:' + port + '/ws', 'v12.stomp');
  let timeout;
  try {
    await new Promise((resolve, reject) => {
      const fail = () => reject(new RequestFailure('stomp.disconnect'));
      ws.onclose = fail;
      ws.onerror = fail;
      timeout = setTimeout(() => reject(new RequestFailure('stomp.timeout')), 15000);
      ws.onopen = () => ws.send('CONNECT\naccept-version:1.2\nhost:localhost\nheart-beat:0,0\nAuthorization:Bearer ' + token + '\n\n\0');
      ws.onmessage = event => {
        if (typeof event.data !== 'string') return fail();
        const frame = event.data.trimStart().replaceAll('\r\n','\n');
        if (frame.startsWith('CONNECTED\n')) {
          ws.send('SUBSCRIBE\nid:lab\ndestination:/user/queue/events\n\n\0');
        } else if (frame.startsWith('MESSAGE\n')) {
          try {
            const payload = JSON.parse(frame.split('\n\n').slice(1).join('\n\n').split('\0')[0]);
            if (payload.action === 'ready' && payload.topic === 'session') resolve();
          } catch { fail(); }
        } else if (frame.startsWith('ERROR')) fail();
      };
    });
  } finally {
    clearTimeout(timeout);
    ws.close();
  }
}
const cursors = [];
async function journey(i) {
  if (mode === 'signed-reconnect') {
    const token = fixtures[i].consumer;
    await subscribe(token);
    const cursor = cursors[i];
    const page = await request('replay', 'realtime/events' +
      (cursor ? '?cursor=' + encodeURIComponent(cursor) : ''), token);
    if (!page?.cursor || page.reset) throw new RequestFailure('replay.reset');
    cursors[i] = page.cursor;
    return;
  }
  if (mode === 'reconnect') {
    const ws = new WebSocket('ws://127.0.0.1:' + port + '/ws');
    try { await once(ws,'open',{signal:AbortSignal.timeout(5000)}); }
    finally { ws.close(); }
    return;
  }
  if (mode !== 'orders') {
    await request('catalog', 'services', fixtures[i]?.consumer);
    return;
  }
  const f = fixtures[i];
  await request('list', 'booking-requests', f.consumer);
  const {id} = await request('create', 'booking-requests', f.consumer, f.booking, f.key);
  if (!/^[a-f0-9-]{36}$/.test(id)) throw Error('Invalid booking');
  const prefix = 'partner/booking-requests/' + id;
  await request('confirm',prefix+'/confirm',f.business,{});
  await request('assign',prefix+'/assign',f.business,{specialistId:f.specialistId});
  await request('accept','pro/jobs/'+id+'/accept',f.pro,{});
}
const rounds = mode === 'recovery' ? 30 : mode === 'orders' ? 1 : 3;
for (let r=0;r<rounds;r++) {
  const before = failures;
  await Promise.all(Array.from({length:users},async (_,i)=>{
    const start = performance.now();
    try {
      await journey(i);
      successful.push(performance.now()-start);
    } catch (error) {
      failures++;
      const bucket = error instanceof RequestFailure ? error.message :
        mode === 'reconnect' ? 'handshake' : 'invalid_result';
      errors[bucket] = (errors[bucket] ?? 0) + 1;
    }
    durations.push(performance.now()-start);
  }));
  console.log(JSON.stringify({round:r+1,failed:failures-before}));
  if (mode === 'recovery') await new Promise(resolve=>setTimeout(resolve,1000));
}
server?.close();

console.log(JSON.stringify({mode,users,journeys:durations.length,failures,errors,signed,p95ms:percentile(durations),successP95ms:percentile(successful)}));
if (failures) process.exitCode=1;
