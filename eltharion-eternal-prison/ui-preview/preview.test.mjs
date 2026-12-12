import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';

const here=new URL('.',import.meta.url);
const html=fs.readFileSync(new URL('index.html',here),'utf8');
const frozen=fs.readFileSync(new URL('version-1.html',here),'utf8').replaceAll('\r\n','\n');
assert.equal(crypto.createHash('sha256').update(frozen).digest('hex'),'af87b17366633984cc5b9830969e7b2d659394291f2349bbf6ff031c92544894','Original version 1 must remain unchanged');
const app=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)][0][1];
new vm.Script(app);
// Small DOM boundary: execute the real page script and its event handlers.
// This checks interactions and output; it does not claim to test browser layout.
const elements=new Map();
function el(id){if(!elements.has(id))elements.set(id,{id,hidden:false,textContent:'',innerHTML:'',value:'',dataset:{},disabled:false,attributes:{},events:{},style:{setProperty(){}},classList:{toggle(){}},setAttribute(k,v){this.attributes[k]=v;},addEventListener(k,f){this.events[k]=f;}});return elements.get(id);}
const variants=['sidebar','dropdown','chips'].map(variant=>({...el('variant-'+variant),dataset:{variant}}));
const designs=['classic','athel'].map(design=>({...el('design-'+design),dataset:{design}}));
const tabs=['all','captured','native'].map(tab=>({...el('tab-'+tab),dataset:{tab}}));
const root=el('preview');root.querySelectorAll=selector=>selector==='[data-variant]'?variants:selector==='[data-tab]'?tabs:selector==='[data-design]'?designs:[];
const document={getElementById:el,addEventListener(){}};
const context={window:{},document,console};
vm.createContext(context);vm.runInContext(fs.readFileSync(new URL('data.js',here),'utf8'),context);vm.runInContext(app,context);
const api=context.window.PRISON_PREVIEW,data=context.window.PRISON_PREVIEW_DATA;
assert.equal(data.rows.length,112);assert.equal(new Set(data.rows.map(r=>r.race)).size,25);
assert(data.rows.every(r=>r.portrait&&r.raceName!=='Другая раса'));
const click=(dataset={},id='')=>root.events.click({target:{closest:()=>({dataset,id,disabled:false,hasAttribute:k=>k==='data-clear'&&dataset.clear})}});
const state=()=>api.getState();
assert.equal(state().design,'athel');
assert(['cellEmpty','cellHover','cellSelected','circle','panel','shards','ring','background'].every(k=>data.art[k]&&fs.existsSync(new URL(data.art[k],here))));
const beforeDesign=JSON.stringify({...state(),design:null});
click({design:'classic'});assert.equal(state().design,'classic');assert.equal(JSON.stringify({...state(),design:null}),beforeDesign);
click({design:'athel'});assert.equal(JSON.stringify({...state(),design:null}),beforeDesign);
assert.equal(api.getRows().length,112);assert.equal(el('page').textContent,'1 / 14');
click({},'next');assert.equal(state().page,2);click({},'previous');assert.equal(state().page,1);
for(const variant of ['sidebar','dropdown','chips']){click({variant});assert.equal(state().variant,variant);assert.equal(el('sidebar').hidden,variant!=='sidebar');assert.equal(el('chips').hidden,variant!=='chips');assert.equal(el('race-trigger').hidden,variant!=='dropdown');}
click({variant:'dropdown'});click({},'race-trigger');assert.equal(el('race-menu').hidden,false);
const greenskins=data.rows.find(r=>r.raceName==='Зеленокожие');click({race:greenskins.race});assert(api.getRows().every(r=>r.race===greenskins.race));assert.equal(el('race-menu').hidden,true);
const filteredDesign=JSON.stringify({...state(),design:null});click({design:'classic'});click({design:'athel'});assert.equal(JSON.stringify({...state(),design:null}),filteredDesign);
assert.equal(el('roster-title').textContent,'Зеленокожие');assert(!el('details').innerHTML.includes('wh_main_sc_grn_greenskins'));
click({race:''});el('search').events.input({target:{value:'Ажаг'}});assert.equal(api.getRows().length,1);assert.equal(api.getRows()[0].key,greenskins.key);
el('search').events.input({target:{value:'нет такого лорда'}});assert.equal(api.getRows().length,0);assert(el('grid').innerHTML.includes('Сбросить фильтры'));
click({clear:true});assert.equal(api.getRows().length,112);
click({tab:'captured'});assert.equal(api.getRows().length,3);click({tab:'native'});assert.equal(api.getRows().length,2);
const selected=state().selected;assert(state().native.includes(selected));click({},'transfer');assert(state().captured.includes(selected));assert(!state().native.includes(selected));assert.equal(api.getRows().length,1);
// An accidental navigation-like click must never spend treasury.
click({},'buy');assert.equal(state().chambers,6);assert.equal(state().treasury,4500);
click({design:'classic'});click({design:'athel'});assert.equal(state().purchase.price,3000);assert.equal(state().treasury,4500);
assert.equal(el('purchase-confirmation').hidden,false);
click({},'cancel-purchase');assert.equal(state().chambers,6);assert.equal(state().treasury,4500);
assert.equal(el('purchase-confirmation').hidden,true);
click({},'buy');click({},'confirm-purchase');
assert.equal(state().chambers,7);assert.equal(state().treasury,1500);assert.equal(el('buy').disabled,true);
click({},'confirm-purchase');click({},'buy');
assert.equal(state().chambers,7);assert.equal(state().treasury,1500);
click({design:'classic'});click({},'reset');assert.equal(state().chambers,6);assert.equal(state().captured.length,3);assert.equal(state().variant,'sidebar');assert.equal(state().design,'classic');
el('sort').events.change({target:{value:'race'}});assert.equal(state().sort,'race');
assert(html.includes('align-items:center;justify-content:center;text-align:center'));
console.log('PASS: original version 1 preserved, two styles without state loss, 112 lords, 25 localized races, three navigation variants, filters/search, pages, selection, transfers and confirmed purchase.');
console.log('Browser layout/visual testing is separate; no game package or saved state was touched.');
