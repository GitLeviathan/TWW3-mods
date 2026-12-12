import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const here=path.dirname(fileURLToPath(import.meta.url));
const types={'.html':'text/html; charset=utf-8','.css':'text/css; charset=utf-8','.js':'text/javascript; charset=utf-8','.png':'image/png'};

export function createPreviewServer(){
  return http.createServer(async(req,res)=>{
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('Cache-Control','no-store');
    if(req.method!=='GET'&&req.method!=='HEAD'){
      res.writeHead(405,{'Allow':'GET, HEAD'});res.end();return;
    }
    let name;
    try{name=decodeURIComponent(new URL(req.url,'http://127.0.0.1').pathname);}
    catch{res.writeHead(400);res.end('Bad URL');return;}
    // Serve only the prototype and its generated art, never repository files.
    if(name==='/')name='/index.html';
    if(!['/index.html','/version-1.html','/athel.css','/data.js','/bonuses.js'].includes(name)&&!/^\/assets\/[a-zA-Z0-9_-]+\.png$/.test(name)){
      res.writeHead(404);res.end('Not found');return;
    }
    try{
      const body=await fs.readFile(path.join(here,name.slice(1)));
      res.writeHead(200,{'Content-Type':types[path.extname(name)],'Content-Length':body.length});
      res.end(req.method==='HEAD'?undefined:body);
    }catch(error){
      res.writeHead(error.code==='ENOENT'?404:500);res.end('Preview asset unavailable');
    }
  });
}

if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  try{
    await fs.access(path.join(here,'data.js'));
    const port=Number(process.env.PORT??4173);
    if(!Number.isInteger(port)||port<1||port>65535)throw Error('PORT must be between 1 and 65535');
    const server=createPreviewServer();
    server.on('error',error=>{
      console.error(error.code==='EADDRINUSE'?`Port ${port} is busy. Open the existing preview or set PORT to another port.`:error.message);
      process.exitCode=1;
    });
    server.listen(port,'127.0.0.1',()=>console.log(`Eltharion UI preview: http://127.0.0.1:${port}\nPress Ctrl+C to stop.`));
  }catch(error){
    console.error(error.code==='ENOENT'?'Run npm run prepare:data first.':error.message);
    process.exitCode=1;
  }
}
