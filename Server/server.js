'use strict';
const http=require('node:http');
const crypto=require('node:crypto');
const fs=require('node:fs');
const path=require('node:path');
const E=require('../Jinro/Resources/engine.js');
const TTL=3*60*60*1000;
function makeServer({storage=null,clock=Date.now}={}){
 let rooms={}; const rates=new Map();
 if(storage&&fs.existsSync(storage)){rooms=JSON.parse(fs.readFileSync(storage,'utf8'));}
 function save(){if(!storage)return;fs.mkdirSync(path.dirname(storage),{recursive:true,mode:0o700});fs.writeFileSync(storage+'.tmp',JSON.stringify(rooms),{mode:0o600});fs.renameSync(storage+'.tmp',storage);}
 function clean(){const now=clock();for(const [code,r]of Object.entries(rooms)){if(r.closed||now-r.lastActivity>TTL)delete rooms[code];else E.tick(r,now,true);}for(const [key,v]of rates)if(now-v.since>60000)rates.delete(key);}
 const timer=setInterval(()=>{clean();save();},2000);timer.unref();
 const server=http.createServer(async(req,res)=>{
 res.setHeader('Content-Type','application/json; charset=utf-8');res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');
 const reply=(status,body)=>{res.writeHead(status);res.end(JSON.stringify(body));};
 try{
 clean();const now=clock();const ip=req.socket.remoteAddress;const rate=rates.get(ip)||{since:now,count:0};rate.count++;rates.set(ip,rate);if(rate.count>6000)return reply(429,{error:'操作が多すぎます。少し待ってください。'});
 const url=new URL(req.url,'http://localhost');
 if(req.method==='GET'&&url.pathname==='/health')return reply(200,{ok:true,version:1});
 let body={};if(req.method==='POST'){let data='';for await(const chunk of req){data+=chunk;if(Buffer.byteLength(data)>32768){reply(413,{error:'送信サイズが大きすぎます。'});req.destroy();return;}}try{body=JSON.parse(data||'{}');}catch{return reply(400,{error:'JSONが不正です。'});}}
 const token=()=>crypto.randomBytes(32).toString('hex');
 const safeName=n=>{n=String(n||'').trim();if(!n||n.length>20)throw Error('名前は1〜20文字です。');return n;};
 if(req.method==='POST'&&url.pathname==='/rooms'){
 if(Object.keys(rooms).length>=200)return reply(503,{error:'部屋が満員です。'});
 let code;do{code=crypto.randomBytes(4).toString('hex').toUpperCase();}while(rooms[code]);
 const id=crypto.randomUUID(),credential=token();const r=E.create(code,id,safeName(body.name),body.config,now);r.auth={[credential]:id};rooms[code]=r;save();return reply(201,{code,token:credential,snapshot:E.snapshot(r,id)});
 }
 const match=url.pathname.match(/^\/rooms\/([A-Z0-9]{8})(?:\/(join|actions))?$/);if(!match)return reply(404,{error:'見つかりません。'});
 const r=rooms[match[1]];if(!r)return reply(404,{error:'セッションが終了したか、コードが違います。'});
 if(req.method==='POST'&&match[2]==='join'){
 const id=crypto.randomUUID(),credential=token();E.join(r,id,safeName(body.name),now);r.auth[credential]=id;save();return reply(201,{code:r.code,token:credential,snapshot:E.snapshot(r,id)});
 }
 const auth=req.headers.authorization?.replace(/^Bearer /,'');const id=r.auth[auth];if(!id)return reply(401,{error:'参加情報が無効です。'});
 const p=r.players.find(p=>p.id===id&&!p.left);if(!p)return reply(401,{error:'退室済みです。'});
 p.lastSeen=now;r.lastActivity=now;r.ignored=r.ignored.filter(x=>x!==id); // foreground polling is a heartbeat; backgrounding is not leaving
 if(req.method==='POST'&&match[2]==='actions')E.act(r,id,body,now);
 else if(req.method!=='GET'||match[2])return reply(405,{error:'操作が不正です。'});
 E.tick(r,now,true);
 if(r.closed){delete rooms[r.code];save();return reply(200,{closed:true});}
 if(p.left){save();return reply(200,{closed:true});}
 const view=E.snapshot(r,id);save();reply(200,{snapshot:view});
 }catch(e){reply(400,{error:e.message||'操作に失敗しました。'});}
 });
 server.on('close',()=>clearInterval(timer));return server;
}
if(require.main===module){const port=Number(process.env.PORT||8787),host=process.env.HOST||'127.0.0.1';const s=makeServer({storage:process.env.DATA_FILE||path.join(__dirname,'data','rooms.json')});s.listen(port,host,()=>console.log(`Jinro API listening on ${host}:${port}`));}
module.exports={makeServer,TTL};
