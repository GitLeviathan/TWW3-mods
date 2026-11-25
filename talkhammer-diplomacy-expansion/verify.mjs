import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { readEntry } from '../mod-tools/pack.mjs';
const pack=new URL('./00_talkhammer_diplomacy_expansion.pack',import.meta.url);
const bytes=readFileSync(pack);
let cursor=28+bytes.readUInt32LE(12);
const entries={};
for(let i=0;i<bytes.readUInt32LE(16);i++) {
  const end=bytes.indexOf(0,cursor+5), name=bytes.toString('utf8',cursor+5,end);
  entries[name]=readEntry(pack,name).toString('utf8'); cursor=end+1;
}
mkdirSync(new URL('./.build-cache/',import.meta.url),{recursive:true});
writeFileSync(new URL('./.build-cache/verify.json',import.meta.url),JSON.stringify(entries));
console.log(`Extracted ${Object.keys(entries).length} package entries for offline verification`);
