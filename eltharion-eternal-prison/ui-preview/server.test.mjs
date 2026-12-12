import assert from 'node:assert/strict';
import {test} from 'node:test';
import {createPreviewServer} from './server.mjs';

test('local preview serves portraits and rejects files outside the prototype',async()=>{
  const server=createPreviewServer();
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const base=`http://127.0.0.1:${server.address().port}`;
  try{
    const page=await fetch(base);
    assert.equal(page.status,200);
    assert.match(page.headers.get('content-type'),/^text\/html/);
    assert((await page.text()).includes('data-variant="sidebar"'));
    const frozen=await fetch(base+'/version-1.html');
    assert.equal(frozen.status,200);assert(!(await frozen.text()).includes('data-design='));
    const style=await fetch(base+'/athel.css');
    assert.equal(style.status,200);assert.match(style.headers.get('content-type'),/^text\/css/);
    const data=await fetch(base+'/data.js');
    assert.equal(data.status,200);
    assert((await data.text()).includes('PRISON_PREVIEW_DATA'));
    const image=await fetch(base+'/assets/portrait-0.png');
    assert.equal(image.status,200);assert.equal(image.headers.get('content-type'),'image/png');
    for(const url of ['/server.mjs','/package.json','/../ui.lua','/assets/%2e%2e%2fserver.mjs','/%00','/assets/missing.png']){
      assert.equal((await fetch(base+url)).status,404,url);
    }
    assert.equal((await fetch(base+'/%zz')).status,400);
    assert.equal((await fetch(base,{method:'POST'})).status,405);
    const head=await fetch(base,{method:'HEAD'});
    assert.equal(head.status,200);assert.equal(await head.text(),'');
  }finally{await new Promise(resolve=>server.close(resolve));}
});
