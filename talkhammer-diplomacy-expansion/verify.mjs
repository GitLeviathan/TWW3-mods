import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { readEntry } from '../mod-tools/pack.mjs';
import assert from 'node:assert/strict';
import { packIndex, decode } from '../changeling-form-preview/game-data.mjs';
const pack=new URL('./00_talkhammer_diplomacy_expansion.pack',import.meta.url);
const bytes=readFileSync(pack);
let cursor=28+bytes.readUInt32LE(12);
const entries={};
for(let i=0;i<bytes.readUInt32LE(16);i++) {
  const end=bytes.indexOf(0,cursor+5), name=bytes.toString('utf8',cursor+5,end);
  const content=readEntry(pack,name);
  if(name.endsWith('.lua') || name.endsWith('.xml')) new TextDecoder('utf-8',{fatal:true}).decode(content);
  entries[name]=content.toString('utf8'); cursor=end+1;
}
mkdirSync(new URL('./.build-cache/',import.meta.url),{recursive:true});
writeFileSync(new URL('./.build-cache/verify.json',import.meta.url),JSON.stringify(entries));
const palette=decode(packIndex(pack).find(e=>e.name==='db\\ui_colours_tables\\talkhammer_group_speakers'));
assert(palette.length>600);
for(const row of palette) {
  for(const value of [row.red,row.green,row.blue]) assert(Number.isInteger(value) && value>=0 && value<=255);
  assert(row.red*0.2126+row.green*0.7152+row.blue*0.0722>=149);
  assert(entries['script\\talkhammer\\lib\\group_colours.lua'].includes('"'+row.key+'"'));
}
console.log(`Verified ${palette.length} faction speaker colours and named UI palette entries`);
console.log(`Extracted ${Object.keys(entries).length} package entries for offline verification`);
