// Install only the three locally built packages. Enable them through the game
// manager afterwards so its own qsum/profile format remains authoritative.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';

const repo=fileURLToPath(new URL('../',import.meta.url));
const gameData=process.argv.find(a=>a.startsWith('--data='))?.slice(7)??'D:/Steam/steamapps/common/Total War WARHAMMER III/data';
const ca=path.join(process.env.APPDATA??'C:/Users/moroz/AppData/Roaming','The Creative Assembly');
const sources=['skaven-undercity-management','skaven-undercity-tracker','changeling-cult-tracker'];
const manifest=JSON.parse(fs.readFileSync(path.join(repo,'mod-tools/local-mod-names.json'),'utf8'));
const sha=b=>createHash('sha256').update(b).digest('hex');
const packages=sources.map(source=>{
 const item=manifest.find(item=>item.source===source);if(!item)throw Error('Missing local mod name: '+source);
 if(path.basename(item.installed)!==item.installed||path.basename(item.pack)!==item.pack)throw Error('Pack name must be a basename');
 const input=path.join(repo,item.source,item.pack),target=path.join(gameData,item.installed),bytes=fs.readFileSync(input);
 if(bytes.toString('ascii',0,4)!=='PFH5'||bytes.readUInt32LE(4)!==3)throw Error('Expected selectable Mod pack: '+input);
 if(item.pack!==item.installed&&fs.existsSync(path.join(gameData,item.pack)))throw Error('Legacy duplicate exists: '+item.pack);
 const previous=fs.existsSync(target)?fs.readFileSync(target):null;
 return {source,input,target,bytes,previous,sha256:sha(bytes)};
});
const profiles=[path.join(ca,'TWMM/config/modprofile_session/wh3.twmods'),path.join(ca,'TWMM/games/wh3/used_mods.txt'),path.join(ca,'TWMM/scripts/used_mods.txt')].filter(fs.existsSync).map(file=>({file,bytes:fs.readFileSync(file)}));
const summary={packages:packages.map(({source,target,sha256})=>({source,target,sha256})),profilesBackedUp:profiles.length};
if(!process.argv.includes('--apply')){console.log(JSON.stringify(summary,null,2));process.exit(0);}

const processes=execFileSync('powershell.exe',['-NoProfile','-NonInteractive','-Command',"Get-Process -Name Warhammer3,twmm,wh3mm,launcher -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName; exit 0"],{encoding:'utf8'}).trim();
if(processes)throw Error('Close the game and mod managers before installation: '+processes);
const timestamp=new Date().toISOString().replaceAll(/[-:]/g,'').replace(/\.\d+Z$/,'Z');
const backup=path.join('D:/ChatGPT/TWW3/backups','skaven-undercities-'+timestamp);
fs.mkdirSync(backup,{recursive:true});
const receipt={createdAtUtc:new Date().toISOString(),packages:[],profiles:[]};
// Every backup is verified before the first installed file is changed.
for(const p of packages){
 if(!fs.readFileSync(p.input).equals(p.bytes))throw Error('Source changed during preparation');
 if(p.previous){const file=path.join(backup,path.basename(p.target));fs.writeFileSync(file,p.previous);if(sha(fs.readFileSync(file))!==sha(p.previous))throw Error('Backup hash mismatch');}
 receipt.packages.push({target:p.target,source:p.input,sha256:p.sha256,previousSha256:p.previous?sha(p.previous):null});
}
for(let i=0;i<profiles.length;i++){
 const p=profiles[i],file=path.join(backup,'profile-'+i+'-'+path.basename(p.file));fs.writeFileSync(file,p.bytes);
 if(!fs.readFileSync(file).equals(p.bytes))throw Error('Profile backup differs');receipt.profiles.push({path:p.file,backup:file,sha256:sha(p.bytes)});
}
for(const p of packages){
 const current=fs.existsSync(p.target)?fs.readFileSync(p.target):null;
 if((p.previous===null)!==(current===null)||p.previous&& !p.previous.equals(current))throw Error('Installed file changed during preparation');
 fs.writeFileSync(p.target,p.bytes);
 if(sha(fs.readFileSync(p.target))!==p.sha256)throw Error('Installed hash mismatch: '+p.target);
}
const receiptPath=path.join(backup,'receipt.json');fs.writeFileSync(receiptPath,JSON.stringify(receipt,null,2)+'\n');
console.log(JSON.stringify({...summary,backup,receipt:receiptPath,verifiedInstalledHashes:packages.length},null,2));
