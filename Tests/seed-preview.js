// Visual QA only. Seed the installed simulator's data container, never a server.
// Existing saves are backed up; no roles or tokens are printed.
const fs=require('node:fs');const path=require('node:path');const E=require('../Jinro/Resources/engine.js');
const dir=path.join(process.argv[2],'Library','Application Support','Jinro');
fs.mkdirSync(dir,{recursive:true,mode:0o700});const file=path.join(dir,'offline-session.json');
if(fs.existsSync(file))fs.copyFileSync(file,file+'.before-visual-qa');
const now=Date.now(),c=E.defaults();const r=E.create('LOCAL-VISUALQA','p0','参加者1',c,now);
for(let i=1;i<c.count;i++)E.join(r,'p'+i,'参加者'+(i+1),now);
E.act(r,'p0',{type:'start'},now);r.deadline=now-1000;E.tick(r,now,false);
fs.writeFileSync(file,JSON.stringify({room:JSON.stringify(r),actor:'p0'}),{mode:0o600});
console.log('Visual QA checkpoint prepared; initial night awaits input.');
