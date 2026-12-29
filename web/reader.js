// Se carga solo al elegir una foto o PDF. El documento nunca se envía al servidor.
window.calendarReadRoster=async(bytes,pdf)=>{
 const path=new URL('reader/',document.baseURI);
 let worker,doc,task;
 async function recognize(image){
   if(!worker){
     const {default:ocr}=await import(new URL('tesseract.esm.min.js',path));
     worker=await ocr.createWorker('spa',1,{
       workerPath:new URL('worker.min.js',path).href,workerBlobURL:false,
       corePath:new URL('tesseract-core-lstm.wasm.js',path).href,
       langPath:path.href.slice(0,-1),cacheMethod:'none'
     });
   }
   return (await worker.recognize(image)).data.text;
 }
 try{
   if(!pdf)return await recognize(new Blob([bytes]));
   const lib=await import(new URL('pdf.min.mjs',path));
   lib.GlobalWorkerOptions.workerSrc=new URL('pdf.worker.min.mjs',path).href;
   task=lib.getDocument({data:bytes.slice(),isEvalSupported:false,useSystemFonts:true});doc=await task.promise;
   if(doc.numPages>8)throw Error('maximum');
   const result=[];
   for(let i=1;i<=doc.numPages;i++){
     const page=await doc.getPage(i);
     const lines=[];
     for(const part of (await page.getTextContent()).items){
       if(!part.str)continue;
       const y=part.transform[5];
       let line=lines.find(l=>Math.abs(l.y-y)<3);
       if(!line){line={y,parts:[]};lines.push(line);}
       line.parts.push(part);
     }
     if(lines.length){
       result.push(lines.sort((a,b)=>b.y-a.y).map(l=>l.parts.sort((a,b)=>a.transform[4]-b.transform[4]).map(p=>p.str).join(' ')).join('\n'));
     }else{
       const normal=page.getViewport({scale:1});
       const viewport=page.getViewport({scale:Math.min(2,2400/Math.max(normal.width,normal.height))});
       const canvas=document.createElement('canvas');
       canvas.width=viewport.width;canvas.height=viewport.height;
       await page.render({canvas,viewport}).promise;
       result.push(await recognize(canvas));
       canvas.width=canvas.height=0;
     }
     page.cleanup();
   }
   return result.join('\n');
 } finally {await worker?.terminate();await task?.destroy();}
};
