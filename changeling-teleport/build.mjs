import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const args=process.argv.slice(2);
if(args.length && (args.length!==2 || args[0]!== '--language' || !['ru','en'].includes(args[1]))) {
  throw new Error('Usage: node build.mjs [--language ru|en]');
}
const language=args[1] ?? 'ru';
function translatedLoc(source, translations) {
  let p=14;const rows=[];
  for(let i=0;i<source.readUInt32LE(10);i++) {
    const row=[];
    for(let j=0;j<2;j++){const n=source.readUInt16LE(p);p+=2;row.push(source.toString('utf16le',p,p+n*2));p+=n*2;}
    const flag=source[p++];
    const value=language==='en' && Object.hasOwn(translations,row[0]) ? translations[row[0]] : row[1];
    rows.push(Buffer.concat([locString(row[0]),locString(value),Buffer.from([flag])]));
  }
  if(p!==source.length)throw new Error('Malformed source localisation');
  return Buffer.concat([source.subarray(0,14),...rows]);
}
function locString(value) {
  const b=Buffer.from(value,'utf16le'),h=Buffer.alloc(2);h.writeUInt16LE(b.length/2);return Buffer.concat([h,b]);
}

const paths = [
  'db/campaign_stance_effects_junctions_tables/tww3_changeling_teleport_range',
  'db/effect_bundles_tables/tww3_changeling_teleport_range',
  'db/effect_bundles_to_effects_junctions_tables/tww3_changeling_teleport_range',
  'text/db/tww3_changeling_teleport_range.loc',
  'script/campaign/mod/changeling_long_jump.lua',
  'ui/templates/changeling_long_jump_button.twui.xml',
  'ui/skins/default/changeling_long_jump_symbol.png',
];

const entries = await Promise.all(paths.map(async (path) => {
  let content = await readFile(new URL(`./pack/${path}`, import.meta.url));
  if(path.endsWith('.loc'))content=translatedLoc(content, {
    'effect_bundles_localised_title_tww3_changeling_bundle_stance_teleport_long_range': 'Stance: Teleport',
    'effect_bundles_localised_description_tww3_changeling_bundle_stance_teleport_long_range': 'Teleport throughout the world, bypassing impassable terrain with the opportunity to attack unsuspecting enemy armies.',
  });
  const metadata = Buffer.alloc(5); // The last byte marks an uncompressed entry.
  metadata.writeUInt32LE(content.length);
  const name = Buffer.from(path.replaceAll('/', '\\') + '\0');
  return { content, index: Buffer.concat([metadata, name]) };
}));

const index = Buffer.concat(entries.map((entry) => entry.index));
const header = Buffer.alloc(28);
header.write('PFH5');
header.writeUInt32LE(3, 4); // Mod, selectable in the launcher.
header.writeUInt32LE(entries.length, 16);
header.writeUInt32LE(index.length, 20);
// Keep the original timestamp so the same assets reproduce the installed pack.
header.writeUInt32LE(Date.parse('2026-11-14T22:02:42Z') / 1000, 24);

const output = new URL('./changeling_teleport_range.pack', import.meta.url);
const pack=Buffer.concat([header, index, ...entries.map((entry) => entry.content)]);
await writeFile(output, pack);
const variant=new URL('./.build-cache/'+language+'/changeling_teleport_range.pack',import.meta.url);
await mkdir(new URL('.',variant),{recursive:true});await writeFile(variant,pack);
console.log(fileURLToPath(output));
console.log(`Language: ${language}; variant: ${fileURLToPath(variant)}`);
