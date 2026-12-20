const {test}=require('node:test');const assert=require('node:assert/strict');const fs=require('node:fs');const os=require('node:os');const path=require('node:path');const {makeServer,TTL}=require('../Server/server.js');const E=require('../Jinro/Resources/engine.js');
async function start(options){const server=makeServer(options);await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));return {server,base:'http://127.0.0.1:'+server.address().port};}
async function request(base,p,{token,body}={}){const response=await fetch(base+p,{method:body?'POST':'GET',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:body?JSON.stringify(body):undefined});return {status:response.status,...await response.json()};}
function config(){const c=E.defaults();c.count=5;c.roles={villager:1,wolf:1,knight:1,seer:1,medium:0,madman:1};return c;}
test('HTTP room creation, joining, auth, chat, persistence, returning after disconnect and 3h expiry',async()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'jinro-api-'));const storage=path.join(dir,'rooms.json');let now=Date.now();let {server,base}=await start({storage,clock:()=>now});
 try{
 const host=await request(base,'/rooms',{body:{name:'主催',config:config()}});assert.equal(host.status,201);const code=host.code;
 const guest=await request(base,`/rooms/${code}/join`,{body:{name:'参加者'}});assert.equal(guest.status,201);assert.notEqual(host.token,guest.token);
 assert.equal((await request(base,`/rooms/${code}`)).status,401);
 const duplicate=await request(base,`/rooms/${code}/join`,{body:{name:'参加者'}});assert.equal(duplicate.status,400);
 const message=await request(base,`/rooms/${code}/actions`,{token:guest.token,body:{type:'chat',text:'よろしく',channel:'public'}});assert.equal(message.status,200);
 const view=await request(base,`/rooms/${code}`,{token:host.token});assert.equal(view.snapshot.messages[0].text,'よろしく');assert.ok(!JSON.stringify(view).includes(guest.token));
 for(let i=2;i<5;i++)await request(base,`/rooms/${code}/join`,{body:{name:'参加者'+i}});
 const game=await request(base,`/rooms/${code}/actions`,{token:host.token,body:{type:'start'}});assert.equal(game.snapshot.phase,'night');assert.ok(game.snapshot.players.every(p=>p.role===null));
 now+=31000;const paused=await request(base,`/rooms/${code}`,{token:host.token});assert.equal(paused.snapshot.paused,true);assert.equal(paused.snapshot.meID,host.snapshot.meID);
 const forbidden=await request(base,`/rooms/${code}/actions`,{token:guest.token,body:{type:'force'}});assert.equal(forbidden.status,400);
 await new Promise(resolve=>server.close(resolve));({server,base}=await start({storage,clock:()=>now}));const restored=await request(base,`/rooms/${code}`,{token:guest.token});assert.equal(restored.snapshot.code,code);assert.equal(restored.snapshot.meID,guest.snapshot.meID);assert.equal(restored.snapshot.phase,'night');
 now+=TTL-1;assert.equal((await request(base,`/rooms/${code}`,{token:host.token})).status,200);now+=TTL+1;assert.equal((await request(base,`/rooms/${code}`,{token:host.token})).status,404);
 }finally{await new Promise(resolve=>server.close(resolve));fs.rmSync(dir,{recursive:true,force:true});}
});
test('explicit leave removes auth, all left deletes room immediately',async()=>{const {server,base}=await start();try{const h=await request(base,'/rooms',{body:{name:'A',config:config()}});const g=await request(base,`/rooms/${h.code}/join`,{body:{name:'B'}});await request(base,`/rooms/${h.code}/actions`,{token:h.token,body:{type:'leave'}});assert.equal((await request(base,`/rooms/${h.code}`,{token:h.token})).status,401);const response=await request(base,`/rooms/${h.code}/actions`,{token:g.token,body:{type:'leave'}});assert.equal(response.closed,true);assert.equal((await request(base,`/rooms/${h.code}`,{token:g.token})).status,404);}finally{await new Promise(resolve=>server.close(resolve));}});
