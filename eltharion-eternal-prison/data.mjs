import fs from 'node:fs';
import zlib from 'node:zlib';
import assert from 'node:assert/strict';
const schema=JSON.parse(fs.readFileSync(new URL('db-schema.json',import.meta.url)));
export function index(file){
  const fd=fs.openSync(file,'r');
  try{
    const h=Buffer.alloc(28);fs.readSync(fd,h,0,28,0);
    if(h.toString('ascii',0,4)!=='PFH5')return [];
    const b=Buffer.alloc(h.readUInt32LE(20));fs.readSync(fd,b,0,b.length,28+h.readUInt32LE(12));
    let p=0,offset=28+h.readUInt32LE(12)+b.length;
    const result=[];
    for(let i=0;i<h.readUInt32LE(16);i++){
      const size=b.readUInt32LE(p),end=b.indexOf(0,p+5);assert(end>=p+5);
      result.push({file,name:b.toString('utf8',p+5,end),size,offset,compressed:!!b[p+4]});
      p=end+1;offset+=size;
    }
    return result;
  }finally{fs.closeSync(fd);}
}
export function bytes(entry){
  const fd=fs.openSync(entry.file,'r'),b=Buffer.alloc(entry.size);
  try{fs.readSync(fd,b,0,b.length,entry.offset);}finally{fs.closeSync(fd);}
  return entry.compressed?zlib.zstdDecompressSync(b.subarray(4)):b;
}
export function decode(entry,table){
  const b=bytes(entry);let p=0,version=0;
  if(b.readUInt32LE(p)===0xfffcfefd){p+=4;p+=2+b.readUInt16LE(p)*2;}
  if(b.readUInt32LE(p)===0xfffefdfc){p+=4;version=b.readUInt32LE(p);p+=4;}
  assert.equal(version,schema[table].version,`${table}: unsupported DB version ${version}`);
  assert.equal(b[p++],1);const count=b.readUInt32LE(p);p+=4;
  function read(type){
    if(type.startsWith('Optional'))return b[p++]?read(type.slice(8)):null;
    if(type==='StringU8'){const n=b.readUInt16LE(p);p+=2;const s=b.toString('utf8',p,p+n);p+=n;return s;}
    if(type==='Boolean')return !!b[p++];
    if(type==='I32'){const n=b.readInt32LE(p);p+=4;return n;}
    if(type==='I64'){const n=Number(b.readBigInt64LE(p));p+=8;return n;}
    if(type==='F32'){const n=b.readFloatLE(p);p+=4;return n;}
      if(type==='F64'){const n=b.readDoubleLE(p);p+=8;return n;}
    if(type==='ColourRGB'){const n=b.readUInt32LE(p);p+=4;return n;}
    throw Error(`Unsupported field ${type}`);
  }
  const rows=Array.from({length:count},()=>Object.fromEntries(schema[table].fields.map(([name,type])=>[name,read(type)])));
  assert.equal(p,b.length,`${table}: DB boundary mismatch`);
  return rows;
}

export function encode(table, rows){
  const {version,fields}=schema[table];
  const number=(length,write,value)=>{
    const data=Buffer.alloc(length);
    data[write](value);
    return data;
  };
  function field(type,value){
    if(type.startsWith('Optional')){
      return value==null?Buffer.from([0]):Buffer.concat([Buffer.from([1]),field(type.slice(8),value)]);
    }
    if(type==='StringU8'){
      const data=Buffer.from(value,'utf8');
      return Buffer.concat([number(2,'writeUInt16LE',data.length),data]);
    }
    if(type==='Boolean')return Buffer.from([value?1:0]);
    if(type==='I32')return number(4,'writeInt32LE',value);
    if(type==='I64')return number(8,'writeBigInt64LE',BigInt(value));
    if(type==='F32')return number(4,'writeFloatLE',value);
    if(type==='ColourRGB')return number(4,'writeUInt32LE',value);
    throw Error(`Unsupported field ${type} in ${table}`);
  }
  const versionHeader=version?[Buffer.from('fcfdfeff','hex'),number(4,'writeUInt32LE',version)]:[];
  return Buffer.concat([...versionHeader,Buffer.from([1]),number(4,'writeUInt32LE',rows.length),
    ...rows.flatMap(row=>fields.map(([name,type])=>{
      assert(Object.hasOwn(row,name),`Missing ${table}.${name}`);
      return field(type,row[name]);
    }))]);
}
