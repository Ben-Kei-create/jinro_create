/* Shared, dependency-free rules engine. Also loaded by JavaScriptCore on Apple platforms. */
(function (root) {
'use strict';
const roles = ['villager','wolf','knight','seer','medium','madman'];
const labels = {villager:'村人',wolf:'人狼',knight:'騎士',seer:'占い師',medium:'霊媒師',madman:'狂人'};
const defaults = () => ({count:13,roles:{villager:6,wolf:3,knight:1,seer:1,medium:1,madman:1},gm:false,daySeconds:540,minDaySeconds:180,shortenDay:true,nightSeconds:180,voteSeconds:90,defenseSeconds:5,firstAttack:false,firstSeer:true,repeatGuard:false,voteOrder:false,speakOrder:false});
function check(c) {
 const errors=[],warnings=[];
 if(!c||typeof c!=='object')return {errors:['設定が不正です。'],warnings:[]};
 for(const key of ['gm','shortenDay','firstAttack','firstSeer','repeatGuard','voteOrder','speakOrder'])if(typeof c[key]!=='boolean')errors.push('ルール設定が不正です。');
 if(!Number.isInteger(c.count)||c.count<5||c.count>20) errors.push('参加人数は5〜20人にしてください。');
 if(!c.roles||roles.some(r=>!Number.isInteger(c.roles[r])||c.roles[r]<0||c.roles[r]>20)) errors.push('役職人数が不正です。');
 else {
 const total=roles.reduce((n,r)=>n+c.roles[r],0), w=c.roles.wolf;
 if(total!==c.count) errors.push('役職の合計を参加人数に合わせてください。');
 if(w<1) errors.push('人狼を1人以上にしてください。');
 if(w>=c.count-w) errors.push('開始時に人狼が生存者の半数以上になる構成は使えません。');
 if(c.roles.madman+w>=c.count/2) warnings.push('人狼陣営が半数以上です。人狼側が有利になります。');
 if(c.roles.seer>1||c.roles.medium>1||c.roles.knight>1) warnings.push('能力者が複数います。村側が有利になりやすい構成です。');
 if(w/c.count<0.15||w/c.count>0.3) warnings.push('人狼の割合が標準例から離れています。難易度が変わります。');
 if(!c.roles.seer) warnings.push('占い師なし：正体を調べる手段が減ります。');
 }
 for(const k of ['daySeconds','minDaySeconds','nightSeconds','voteSeconds','defenseSeconds']) if(!Number.isInteger(c[k])||c[k]<5||c[k]>1800) errors.push('時間は5〜1800秒で設定してください。');
 if(c.minDaySeconds>c.daySeconds) errors.push('最短の議論時間は初日の時間以下にしてください。');
 return {errors,warnings};
}
function fail(text){throw new Error(text);}
function alive(r){return r.players.filter(p=>p.alive&&!p.gm);}
function name(r,id){return r.players.find(p=>p.id===id)?.name||'不明';}
function log(r,text){r.log.push({id:String(++r.seq),text,time:r.now}); if(r.log.length>500)r.log.shift();}
function setPhase(r,phase,seconds){r.phaseReady={};r.phase=phase;r.deadline=r.now+seconds*1000;r.remaining=null;}
function dayTime(r){return Math.max(r.config.minDaySeconds,r.config.daySeconds-(r.config.shortenDay?(r.day-1)*60:0));}
function create(code,ownerID,ownerName,c,now){
 const v=check(c);if(v.errors.length)fail(v.errors.join('\n'));
 return {code,ownerID,config:c,players:[{id:ownerID,name:ownerName,gm:c.gm,alive:true,left:false,lastSeen:now}],phase:'lobby',day:0,deadline:null,remaining:null,paused:false,pauseReason:'',ignored:[],roles:{},votes:{},actions:{},infos:{},guardHistory:{},messages:[],log:[],seq:0,candidates:[],runoff:0,speakers:[],order:[],now,lastActivity:now,closed:false};
}
function join(r,id,n,now){
 if(r.phase!=='lobby')fail('すでに開始しています。新規参加はできません。');
 if(r.players.filter(p=>!p.gm&&!p.left).length>=r.config.count)fail('定員に達しています。');
 n=String(n||'').trim(); if(!n||n.length>20)fail('名前は1〜20文字です。');
 if(r.players.some(p=>!p.left&&p.name===n))fail('その名前は使用中です。');
 r.players.push({id,name:n,gm:false,alive:true,left:false,lastSeen:now});r.lastActivity=now;
}
function privateInfo(r,id,text){(r.infos[id] ||= []).push(text);}
function pause(r,reason){if(r.paused||r.phase==='lobby'||r.phase==='ended')return;r.remaining=Math.max(0,(r.deadline||r.now)-r.now);r.deadline=null;r.paused=true;r.pauseReason=reason;log(r,reason);}
function resume(r){if(!r.paused)return;r.paused=false;r.pauseReason='';r.deadline=r.now+(r.remaining||0);r.remaining=null;log(r,'ゲームを再開しました。');}
function winner(r){const a=alive(r),w=a.filter(p=>r.roles[p.id]==='wolf').length;if(w===0||w>=a.length-w){r.winner=w===0?'村人陣営':'人狼陣営';r.phase='ended';r.deadline=null;r.paused=false;log(r,r.winner+'の勝利。');return true;}return false;}
function beginDay(r){r.day++;r.actions={};r.votes={};r.candidates=[];r.runoff=0;r.speakers=r.config.speakOrder?alive(r).map(p=>p.id):[];r.order=r.config.voteOrder?alive(r).map(p=>p.id):[];setPhase(r,'morning',15);log(r,r.day+'日目の朝です。');}
function beginNight(r){r.actions={};r.candidates=[];r.runoff=0;setPhase(r,'night',r.config.nightSeconds);log(r,'第'+r.day+'夜です。');}
function beginVote(r){r.votes={};setPhase(r,'vote',r.config.voteSeconds);log(r,r.candidates.length?'決選投票を始めます。':'投票を始めます。');}
function voters(r){return alive(r).filter(p=>!r.candidates.includes(p.id));}
function tally(r,force){
 const vs=voters(r);if(!force&&vs.some(p=>!r.votes[p.id]))fail('全員の投票を待っています。');
 const counts={};for(const p of vs)if(r.votes[p.id])counts[r.votes[p.id]]=(counts[r.votes[p.id]]||0)+1;
 log(r,'投票結果：'+vs.map(p=>p.name+' → '+(r.votes[p.id]?name(r,r.votes[p.id]):'棄権')).join(' / '));
 const max=Math.max(0,...Object.values(counts));const tied=Object.keys(counts).filter(id=>counts[id]===max);
 if(tied.length===1){const id=tied[0];r.players.find(p=>p.id===id).alive=false;log(r,name(r,id)+'が処刑されました。');for(const p of alive(r))if(r.roles[p.id]==='medium')privateInfo(r,p.id,name(r,id)+'：'+(r.roles[id]==='wolf'?'人狼':'人間'));if(!winner(r))beginNight(r);return;}
 if(!tied.length){log(r,'有効票なし。処刑はありません。');beginNight(r);return;}
 if(r.candidates.length)r.runoff++;
 if(r.runoff>=2){log(r,'決選投票が2回同票のため、処刑はありません。');beginNight(r);return;}
 r.candidates=tied;r.votes={};setPhase(r,'defense',r.config.defenseSeconds*tied.length);log(r,'同票。候補者の最終弁明を行います。');
}
function nightActors(r){return alive(r).filter(p=>['wolf','seer','knight'].includes(r.roles[p.id]) && !(r.day===0&&((r.roles[p.id]==='wolf'&&!r.config.firstAttack)||(r.roles[p.id]==='seer'&&!r.config.firstSeer)||(r.roles[p.id]==='knight'&&!r.config.firstAttack))));}
function resolveNight(r,force){
 if(!force&&nightActors(r).some(p=>!r.actions[p.id]))fail('夜の行動を待っています。');
 const counts={};for(const p of alive(r))if(r.roles[p.id]==='wolf'&&r.actions[p.id]){const t=r.actions[p.id];counts[t]=(counts[t]||0)+1;}
 const max=Math.max(0,...Object.values(counts)),ts=Object.keys(counts).filter(x=>counts[x]===max);
 const target=ts.length===1?ts[0]:null;
 const guards=alive(r).filter(p=>r.roles[p.id]==='knight'&&r.actions[p.id]).map(p=>r.actions[p.id]);
 for(const p of alive(r))if(r.roles[p.id]==='knight')r.guardHistory[p.id]=r.actions[p.id]||null;
 let victim=null;if(target&&!guards.includes(target)&&(r.day>0||r.config.firstAttack)){victim=target;r.players.find(p=>p.id===target).alive=false;}
 r.lastVictim=victim;log(r,victim?name(r,victim)+'が襲撃されました。':'今夜の犠牲者はいません。');
 if(!winner(r))beginDay(r);
}
function act(r,actor,cmd,now){
 r.revision=(r.revision||0)+1;r.now=now;r.lastActivity=now;const p=r.players.find(p=>p.id===actor&&!p.left);if(!p)fail('参加情報が無効です。');p.lastSeen=now;
 const owner=actor===r.ownerID;
 const control=()=>{if(!owner)fail('作成者のみ操作できます。');};
 if(cmd.type==='leave'){p.left=true;if(r.players.every(x=>x.left)){r.closed=true;return;}if(owner){r.ownerID=r.players.find(x=>!x.left)?.id;log(r,'作成者が退室し、進行操作を引き継ぎました。');}pause(r,p.name+'が退室しました。相談して継続か終了を選んでください。');return;}
 if(cmd.type==='close'){control();r.closed=true;return;}
 if(cmd.type==='pause'){control();pause(r,'進行を一時停止しました。');return;}
 if(cmd.type==='resume'){control();r.ignored=r.players.filter(x=>x.left||now-x.lastSeen>30000).map(x=>x.id);resume(r);return;}
 if(cmd.type==='chat'){
 const text=String(cmd.text||'').trim();if(!text||text.length>1000)fail('メッセージは1〜1000文字です。');
 const channel=cmd.channel||'public';if(!['public','wolves','gm'].includes(channel))fail('送信先が不正です。');
 if(channel==='public'&&r.phase!=='lobby'&&r.phase!=='ended'&&(!p.alive||r.phase==='night'))fail('夜または脱落後は全体に送信できません。');
 if(channel==='wolves'&&(r.roles[actor]!=='wolf'||!p.alive||r.phase!=='night'))fail('人狼の夜のみ使えます。');
 let to=null;if(channel==='gm'){if(!r.config.gm)fail('GMはいません。');to=p.gm?cmd.target:r.players.find(x=>x.gm)?.id;if(!to||!r.players.some(x=>x.id===to&&!x.left)||to===actor)fail('送信先を選んでください。');}
 r.messages.push({id:String(++r.seq),sender:actor,senderName:p.name,text,channel,to,time:now});if(r.messages.length>300)r.messages.shift();return;
 }
 if(cmd.type==='kick'){control();if(r.phase!=='lobby'||cmd.target===actor)fail('待機中の参加者だけ退出できます。');r.players=r.players.filter(x=>x.id!==cmd.target);return;}
 if(cmd.type==='scenario'){
 control();if(!r.config.gm||r.phase!=='lobby')fail('途中からの開始は、開始前のGMありモードで使えます。');
 if(!Number.isInteger(cmd.day)||cmd.day<1||cmd.day>30||!['morning','day','night'].includes(cmd.phase))fail('日数と時間帯を確認してください。');
 const list=cmd.players;if(!Array.isArray(list)||list.length!==r.config.count)fail('全員の状態を設定してください。');
 const counts={};for(const p of alive(r)){const x=list.find(x=>x.id===p.id);if(!x||!roles.includes(x.role)||typeof x.alive!=='boolean')fail('役職と生存状態を確認してください。');counts[x.role]=(counts[x.role]||0)+1;}
 if(roles.some(x=>(counts[x]||0)!==r.config.roles[x]))fail('役職人数を準備画面の配役に合わせてください。');
 const living=list.filter(x=>x.alive),wolves=living.filter(x=>x.role==='wolf').length;if(!wolves||wolves>=living.length-wolves)fail('その生存状態ではすでに勝敗が決まっています。');
 for(const x of list){r.roles[x.id]=x.role;r.players.find(p=>p.id===x.id).alive=x.alive;r.infos[x.id]=x.info?[String(x.info).slice(0,2000)]:[];if(x.lastGuard){if(x.role!=='knight'||!r.players.some(p=>p.id===x.lastGuard&&p.id!==x.id))fail('前夜の護衛先を確認してください。');r.guardHistory[x.id]=x.lastGuard;}}
 r.day=cmd.day;r.actions={};r.votes={};r.speakers=r.config.speakOrder?alive(r).map(p=>p.id):[];r.order=r.config.voteOrder?alive(r).map(p=>p.id):[];setPhase(r,cmd.phase,cmd.phase==='night'?r.config.nightSeconds:cmd.phase==='morning'?15:dayTime(r));log(r,'GMが設定した状態から開始しました。過去の投票・行動は引き継ぎません。');return;
 }
 if(cmd.type==='start'){
 control();if(r.phase!=='lobby')fail('すでに開始しています。');const a=alive(r).filter(x=>!x.left);if(a.length!==r.config.count)fail('設定人数がそろっていません。');
 let deck=[];roles.forEach(x=>{for(let i=0;i<r.config.roles[x];i++)deck.push(x);});for(let i=deck.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[deck[i],deck[j]]=[deck[j],deck[i]];}
 a.forEach((x,i)=>{r.roles[x.id]=deck[i];r.infos[x.id]=[];});r.day=0;r.actions={};setPhase(r,'night',r.config.nightSeconds);log(r,'役職を配布しました。最初の夜を始めます。');return;
 }
 if(r.paused)fail('一時停止中です。');
 if(cmd.type==='ready'||cmd.type==='unready'){
 if(p.gm||!p.alive||['lobby','ended'].includes(r.phase))fail('今は完了を報告できません。');
 if(cmd.phaseKey!==r.day+'.'+r.phase+'.'+r.runoff)fail('フェーズが変わりました。現在の画面で報告してください。');
 r.phaseReady ||= {};if(cmd.type==='ready')r.phaseReady[actor]=true;else delete r.phaseReady[actor];return;
 }
 if(cmd.type==='spoken'){if(!r.config.speakOrder||r.phase!=='day')fail('発言順は無効です。');const id=r.speakers[0];if(actor!==id&&!owner)fail('本人または作成者が操作してください。');r.speakers.shift();return;}
 if(cmd.type==='vote'){
 if(r.phase!=='vote'||!p.alive||p.gm||r.candidates.includes(actor))fail('今は投票できません。');
 const t=alive(r).find(x=>x.id===cmd.target);if(!t||t.id===actor||(r.candidates.length&&!r.candidates.includes(t.id)))fail('投票先が不正です。');
 if(r.votes[actor])fail('投票は確定済みです。');r.votes[actor]=t.id;if(voters(r).every(x=>r.votes[x.id]))tally(r,false);return;
 }
 if(cmd.type==='night'){
 if(r.phase!=='night'||!nightActors(r).some(x=>x.id===actor))fail('夜の行動はありません。');if(r.actions[actor])fail('行動は確定済みです。');
 const role=r.roles[actor],t=alive(r).find(x=>x.id===cmd.target);if(!t||t.id===actor||(role==='wolf'&&r.roles[t.id]==='wolf'))fail('対象が不正です。');
 if(role==='knight'&&!r.config.repeatGuard&&r.guardHistory[actor]===t.id)fail('同じ人を続けて護衛できません。');
 r.actions[actor]=t.id;if(role==='seer')privateInfo(r,actor,(r.day===0?'初夜':'第'+r.day+'夜')+'・'+t.name+'：'+(r.roles[t.id]==='wolf'?'人狼':'人間'));return;
 }
 if(cmd.type==='advance'||cmd.type==='force'){
 control();const force=cmd.type==='force';
 switch(r.phase){case 'morning':setPhase(r,'day',dayTime(r));break;case 'day':beginVote(r);break;case 'defense':beginVote(r);break;case 'vote':tally(r,force);break;case 'night':resolveNight(r,force);break;default:fail('進行できません。');}return;
 }
 fail('未対応の操作です。');
}
function tick(r,now,online){
 r.revision=(r.revision||0)+1;r.now=now;if(r.phase==='lobby'||r.phase==='ended'||r.closed)return;
 if(online){const lost=r.players.filter(p=>!p.left&&!r.ignored.includes(p.id)&&now-p.lastSeen>30000);if(lost.length)pause(r,lost.map(p=>p.name).join('、')+'の接続を待っています。');
 if(r.paused&&r.pauseReason.includes('接続を待って')&&r.players.every(p=>p.left||r.ignored.includes(p.id)||now-p.lastSeen<=30000))resume(r);}
 if(r.paused||!r.deadline||now<r.deadline)return;
 if(r.phase==='morning'){setPhase(r,'day',dayTime(r));return;}
 if(r.phase==='day'||r.phase==='defense'){beginVote(r);return;}
 if(r.phase==='vote'&&voters(r).every(p=>r.votes[p.id]))tally(r,false);
 if(r.phase==='night'&&nightActors(r).every(p=>r.actions[p.id]))resolveNight(r,false);
}
function snapshot(r,id){
 const me=r.players.find(p=>p.id===id&&!p.left);if(!me)fail('退室済みです。');
 const gm=me.gm, end=r.phase==='ended';const myRole=r.roles[id]||null;
 const targets=alive(r).filter(p=>p.id!==id&&(r.phase!=='vote'||!r.candidates.length||r.candidates.includes(p.id))&&(r.phase!=='night'||myRole!=='wolf'||r.roles[p.id]!=='wolf')&&(r.phase!=='night'||myRole!=='knight'||r.config.repeatGuard||r.guardHistory[id]!==p.id)).map(p=>p.id);
 return {readyIDs:Object.keys(r.phaseReady||{}).filter(id=>r.phaseReady[id]&&r.players.some(p=>p.id===id&&p.alive&&!p.gm&&!p.left)),revision:r.revision||0,serverNow:r.now,code:r.code,ownerID:r.ownerID,meID:id,config:r.config,phase:r.phase,day:r.day,deadline:r.deadline,paused:r.paused,pauseReason:r.pauseReason,remaining:r.remaining,winner:r.winner||null,lastVictim:r.lastVictim||null,players:r.players.map(p=>({id:p.id,name:p.name,gm:p.gm,alive:p.alive,left:p.left,connected:r.now-p.lastSeen<=30000,role:(gm||end)?r.roles[p.id]||null:null})),myRole,infos:r.infos[id]||[],wolfNames:myRole==='wolf'?r.players.filter(p=>r.roles[p.id]==='wolf').map(p=>p.name):[],messages:r.messages.filter(m=>m.channel==='public'||(m.channel==='gm'&&(m.sender===id||m.to===id))||(m.channel==='wolves'&&myRole==='wolf')),log:r.log,candidates:r.candidates,runoff:r.runoff,speakers:r.speakers,order:r.order,voted:!!r.votes[id],acted:!!r.actions[id],nightReady:gm&&r.phase==='night'?nightActors(r).every(p=>!!r.actions[p.id]):null,pendingNightNames:gm&&r.phase==='night'?nightActors(r).filter(p=>!r.actions[p.id]).map(p=>p.name):[],canAct:r.phase==='night'&&nightActors(r).some(p=>p.id===id),canVote:r.phase==='vote'&&voters(r).some(p=>p.id===id),targets,nextVoter:r.config.voteOrder?(r.order.find(x=>voters(r).some(p=>p.id===x)&&!r.votes[x])||null):null,submittedVotes:Object.keys(r.votes).length,neededVotes:voters(r).length,closed:r.closed};
}
const api={roles,labels,defaults,check,create,join,act,tick,snapshot,pause,resume};root.JinroEngine=api;if(typeof module!=='undefined')module.exports=api;
})(globalThis);
