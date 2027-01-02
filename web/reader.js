// Se carga solo al elegir una foto o PDF. El documento nunca se envía al servidor.
window.calendarReadRoster=async(bytes,pdf,table=false)=>{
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
   if(!table)return (await worker.recognize(image)).data.text;
   await worker.setParameters({tessedit_pageseg_mode:'6',preserve_interword_spaces:'1'});
   const {data}=await worker.recognize(image,{}, {blocks:true,text:true});
   const words=[];
   for(const block of data.blocks||[])for(const para of block.paragraphs)for(const line of para.lines)for(const word of line.words){
     const {x0,y0,x1,y1}=word.bbox;
     const glyphs=(word.symbols||[]).filter(s=>s.text.trim());
     // OCR may merge adjacent codes. Split only across large physical gaps.
     let group=[];
     function emit(){
       if(!group.length)return;
       const a=group[0].bbox,b=group.at(-1).bbox;
       words.push([group.map(s=>s.confidence<45?'?':s.text).join(''),(a.x0+b.x1)/2,(y0+y1)/2,y1-y0,a.x0,y0,b.x1,y1]);
       group=[];
     }
     for(const g of glyphs){
       if(group.length && g.bbox.x0-group.at(-1).bbox.x1>(y1-y0)*.75)emit();
       group.push(g);
     }
     emit();
     if(!glyphs.length)words.push([word.confidence<30?'?':word.text,(x0+x1)/2,(y0+y1)/2,y1-y0]);
   }
   // Recheck isolated, single-character cells against white margins.
   const header=words.find(w=>w[0]==='1'&&words.some(q=>q[0]==='2'&&Math.abs(q[2]-w[2])<w[3]*.5&&q[1]>w[1]));
   if(header){
     const src=image instanceof Blob?await createImageBitmap(image):image;
     const tile=document.createElement('canvas'),ctx=tile.getContext('2d');
     await worker.setParameters({tessedit_pageseg_mode:'10'});
     let budget=180;
     for(const w of words){
       const [,x,y,h,l,t,r,b]=w;
       if(l==null||x<header[1]-h||y<header[2]+h*.7||r-l>h*1.35||h<6)continue;
       if(--budget<0)break;
       tile.width=tile.height=96;
       ctx.fillStyle='white';ctx.fillRect(0,0,96,96);
       const width=(r-l)*48/h;
       ctx.drawImage(src,l,t,r-l,b-t,48-width/2,24,width,48);
       const {data:cell}=await worker.recognize(tile);
       if(cell.confidence>=65 && /^[A-Z0-9]$/i.test(cell.text.trim()))w[0]=cell.text.trim();
     }
     if(image instanceof Blob)src.close();
   }
   return words.length?words.map(w=>w.slice(0,4)):data.text;
 }
 try{
   if(!pdf){
     const data=await recognize(new Blob([bytes]));
     return table?JSON.stringify([data]):data;
   }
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
     if(table && lines.length>1){
       result.push(lines.flatMap(l=>l.parts.map(p=>[p.str,p.transform[4]+p.width/2,-p.transform[5],p.height||10])));
     }else if(lines.length&&!table){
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
   return table?JSON.stringify(result):result.join('\n');
 } finally {await worker?.terminate();await task?.destroy();}
};
