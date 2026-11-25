import assert from 'node:assert/strict';
import { packIndex, decode } from '../changeling-form-preview/game-data.mjs';

// Named UI colours use the game's supported [[col:key]] markup.
export function factionColours(database) {
  const entry = packIndex(database).find(e => e.name === 'db\\factions_tables\\data__');
  assert(entry, 'Missing faction colour data');
  const factions = decode(entry);
  const int = n => { const b=Buffer.alloc(4); b.writeInt32LE(n); return b; };
  const string = s => { const b=Buffer.from(s); const n=Buffer.alloc(2); n.writeUInt16LE(b.length); return Buffer.concat([n,b]); };
  const rows=[], names=[];
  for (const faction of factions) {
    assert.match(faction.key, /^[a-zA-Z0-9_-]+$/);
    const rgb = faction.primary_colour;
    assert.match(rgb, /^[0-9a-f]{6}$/i);
    let channels = [0,2,4].map(i => parseInt(rgb.slice(i,i+2),16));
    // Mix dark colours toward white, preserving hue on the dark conversation panel.
    const brightness = channels.reduce((n,v,i) => n+v*[0.2126,0.7152,0.0722][i],0);
    const lift = Math.max(0,(150-brightness)/(255-brightness));
    channels = channels.map(v => Math.round(v+(255-v)*lift));
    const [red,green,blue]=channels;
    const key='th_group_'+faction.key;
    // ui_colours v3: blue, green, key, red, description, show_in_uied, can_player_set.
    rows.push(Buffer.concat([int(blue),int(green),string(key),int(red),string('TalkHammer group speaker'),Buffer.from([0,0])]));
    names.push('['+JSON.stringify(faction.key)+']='+JSON.stringify(key));
  }
  const header=Buffer.alloc(13); header.writeUInt32LE(0xfffefdfc,0); header.writeUInt32LE(3,4);
  header[8]=1; header.writeUInt32LE(rows.length,9);
  return { table:Buffer.concat([header,...rows]), lua:Buffer.from('return {\n'+names.join(',\n')+'\n}\n'), count:rows.length };
}
