import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const dir=fileURLToPath(new URL('.',import.meta.url));
function pack(path) {
 const b=readFileSync(path); assert.equal(b.toString('ascii',0,4),'PFH5');
 const result=new Map();let p=28+b.readUInt32LE(12),off=p+b.readUInt32LE(20);
 for(let i=0;i<b.readUInt32LE(16);i++) {const n=b.readUInt32LE(p),end=b.indexOf(0,p+5);assert.equal(b[p+4],0);result.set(b.toString('utf8',p+5,end),b.subarray(off,off+n));p=end+1;off+=n;}
 assert.equal(off,b.length);return result;
}
function loc(b) {
 let p=14;const rows=[];for(let i=0;i<b.readUInt32LE(10);i++) {const row=[];for(let j=0;j<2;j++){const n=b.readUInt16LE(p);p+=2;row.push(b.toString('utf16le',p,p+n*2));p+=n*2;}row.push(b[p++]);rows.push(row);}assert.equal(p,b.length);return rows;
}
const builds={};
for(const lang of ['ru','en']) {
 const run=spawnSync(process.execPath,[dir+'build.mjs','--language',lang],{encoding:'utf8'});assert.equal(run.status,0,run.stderr);
 builds[lang]=pack(dir+'.build-cache/'+lang+'/tricksters_staff_transfer_settlement.pack');
}
assert.deepEqual([...builds.ru.keys()],[...builds.en.keys()]);
for(const [key,data] of builds.ru) {
 if(!key.endsWith('.loc'))assert.deepEqual(data,builds.en.get(key),key+' must remain language-independent');
 else {const ru=loc(data),en=loc(builds.en.get(key));assert.equal(ru.length,en.length);for(let i=0;i<ru.length;i++){assert.equal(ru[i][0],en[i][0]);assert.equal(ru[i][2],en[i][2]);}assert.equal(ru[0][1],'Восстановление всех Великих перемен: 1 ход');assert.equal(en[0][1],'All Changing of the Ways cooldowns: 1 turn');assert(ru.slice(1).every(row=>row[1]===''));assert(en.slice(1).every(row=>row[1]===''));}
}
const invalid=spawnSync(process.execPath,[dir+'build.mjs','--language','fr'],{encoding:'utf8'});assert.notEqual(invalid.status,0,'Reject unsupported locale');
console.log('RU/EN static localisation and gameplay parity passed');
