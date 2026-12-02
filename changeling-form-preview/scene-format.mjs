// Narrow CAAB scene editor. Unknown scalar payloads and untouched records are
// retained; unsupported formats fail closed instead of guessing at byte offsets.
import assert from 'node:assert/strict';

const sizes = new Map([[1,1],[2,1],[3,2],[4,4],[5,8],[6,1],[7,2],[8,4],[9,8],[10,4],[11,8],
  [12,8],[13,12],[14,4],[15,4],[16,2],[18,0],[19,0],[20,0],[21,0],[22,1],[23,2],[24,3],
  [25,0],[26,1],[27,2],[28,3],[29,0],[33,4],[35,1],[36,2],[37,4]]);
function varint(value) {
  const out=[value & 127];
  while ((value=Math.floor(value/128))) out.unshift((value & 127)|128);
  return Buffer.from(out);
}
function u16(value) { const b=Buffer.alloc(2); b.writeUInt16LE(value); return b; }
function u32(value) { const b=Buffer.alloc(4); b.writeUInt32LE(value); return b; }

export function readScene(bytes) {
  assert.equal(bytes.readUInt32LE(0),0xabca,'Expected CAAB scene');
  const tableOffset=bytes.readUInt32LE(12);
  let p=tableOffset;
  const names=[];
  const nameCount=bytes.readUInt16LE(p);p+=2;
  for(let i=0;i<nameCount;i++) {const n=bytes.readUInt16LE(p);p+=2;names.push(bytes.toString('ascii',p,p+n));p+=n;}
  const strings=(wide)=>{
    const out=[];const count=bytes.readUInt32LE(p);p+=4;
    for(let i=0;i<count;i++) {const n=bytes.readUInt16LE(p);p+=2;const s=bytes.toString(wide?'utf16le':'latin1',p,p+n*(wide?2:1));p+=n*(wide?2:1);const id=bytes.readUInt32LE(p);p+=4;out.push({id,value:s});}
    return out;
  };
  const utf16=strings(true),ascii=strings(false);
  assert.equal(p,bytes.length,'Trailing scene data');
  p=16;
  const readVar=()=>{let n=0,v;do {v=bytes[p++];n=n*128+(v&127);} while(v&128);return n;};
  const node=(root=false)=>{
    const start=p,tag=bytes[p++];
    if(tag&128) {
      assert(!(tag&64),'Block records are outside the simple-scene format');
      let name,version;
      if(root||(tag&32)){name=bytes.readUInt16LE(p);p+=2;version=bytes[p++];}
      else {name=((tag&1)<<8)|bytes[p++];version=(tag&30)>>1;}
      const prefix=bytes.subarray(start,p),length=readVar(),end=p+length,children=[];
      assert(end<=tableOffset,'Scene record exceeds node section');
      while(p<end)children.push(node());
      assert.equal(p,end);
      return {name:names[name],version,prefix,children};
    }
    assert(sizes.has(tag),`Unsupported scene scalar ${tag}`);
    const payload=bytes.subarray(p,p+sizes.get(tag));p+=payload.length;
    return {tag,payload};
  };
  const root=node(true);assert.equal(p,tableOffset);
  return {header:bytes.subarray(0,12),names,utf16,ascii,root};
}

export function writeScene(scene) {
  const encode=n=>n.children
    ? (()=>{const children=Buffer.concat(n.children.map(encode));return Buffer.concat([n.prefix,varint(children.length),children]);})()
    : Buffer.concat([Buffer.from([n.tag]),n.payload]);
  const root=encode(scene.root);
  const strings=(list,wide)=>Buffer.concat([u32(list.length),...list.map(s=>{
    const b=Buffer.from(s.value,wide?'utf16le':'latin1');return Buffer.concat([u16(b.length/(wide?2:1)),b,u32(s.id)]);
  })]);
  const names=Buffer.concat([u16(scene.names.length),...scene.names.map(s=>Buffer.concat([u16(s.length),Buffer.from(s,'ascii')]))]);
  return Buffer.concat([scene.header,u32(16+root.length),root,names,strings(scene.utf16,true),strings(scene.ascii,false)]);
}

export function value(scene,node) {
  if(node.tag===15)return scene.ascii.find(s=>s.id===node.payload.readUInt32LE()).value;
  if(node.tag===10)return node.payload.readFloatLE();
  if(node.tag===29)return 0;
  throw Error(`Unsupported accessor ${node.tag}`);
}
function float(node,v) {assert(Number.isFinite(v));node.tag=10;node.payload=Buffer.alloc(4);node.payload.writeFloatLE(v);}

export function adaptScene(template,model,{height=model.height,yaw=0,animationSet=''}={}) {
  const scene=readScene(template),nodes=scene.root.children;
  assert.equal(scene.root.version,3,'Unsupported scene root version');
  const named=name=>nodes.filter(n=>n.name===name);
  assert.equal(named('VARIANT_MODEL_ELEMENT').length,1);
  assert.equal(named('ANIMATION_ELEMENT').length,1);
  assert.equal(named('CAMERA_ELEMENT').length,1);
  const replace=(node,text)=>{
    const id=Math.max(-1,...scene.ascii.map(s=>s.id))+1;
    scene.ascii.push({id,value:text});node.tag=15;node.payload=u32(id);
  };
  const modelNode=named('VARIANT_MODEL_ELEMENT')[0];
  const animNode=named('ANIMATION_ELEMENT')[0];
  assert.equal(modelNode.version,4,'Unsupported model element version');
  assert.equal(animNode.version,11,'Unsupported animation element version');
  assert.equal(named('CAMERA_ELEMENT')[0].version,3,'Unsupported camera element version');
  const modelTransform=nodes[nodes.indexOf(modelNode)-1];
  const cameraTransform=nodes[nodes.indexOf(named('CAMERA_ELEMENT')[0])-1];
  assert(modelTransform.name==='ELEMENT'&&cameraTransform.name==='ELEMENT');
  assert.equal(modelTransform.version,6,'Unsupported model transform version');
  assert.equal(cameraTransform.version,6,'Unsupported camera transform version');
  for(const node of [nodes[3],modelNode.children[0],animNode.children[0],animNode.children[5]])assert.equal(node.tag,15,'Expected scene string reference');
  for(const node of [modelTransform.children[16],...([7,9,11].map(i=>cameraTransform.children[i]))])assert([10,29].includes(node.tag),'Expected float transform');
  assert(model.animation&&model.animation.toLowerCase().includes('/'+model.skeleton.toLowerCase()+'/'),'Animation/rig mismatch');
  replace(nodes[3],''); // Frontend environments must not change campaign lighting.
  replace(modelNode.children[0],model.asset);
  replace(animNode.children[0],model.animation);
  replace(animNode.children[5],animationSet);
  // The working control camera is preserved, scaled about the model origin.
  const ratio=height/2.2;
  assert(ratio>0&&ratio<100);
  for(const i of [7,9,11])float(cameraTransform.children[i],value(scene,cameraTransform.children[i])*ratio);
  float(modelTransform.children[16],yaw);
  return writeScene(scene);
}
