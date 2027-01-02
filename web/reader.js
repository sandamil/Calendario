// Limit the decoded photo before handing it to Dart on mobile browsers.
window.calendarRosterPhoto=async bytes=>{
 const src=await createImageBitmap(new Blob([bytes]));
 try{
   const scale=Math.min(1,2400/Math.max(src.width,src.height));
   const canvas=document.createElement('canvas');
   canvas.width=Math.round(src.width*scale);canvas.height=Math.round(src.height*scale);
   const ctx=canvas.getContext('2d');
   ctx.fillStyle='white';ctx.fillRect(0,0,canvas.width,canvas.height);
   ctx.drawImage(src,0,0,canvas.width,canvas.height);
   const jpeg=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',.95));
   canvas.width=canvas.height=0;
   return new Uint8Array(await jpeg.arrayBuffer());
 }finally{src.close();}
};

async function cleanRoster(image){
 const src=image instanceof Blob?await createImageBitmap(image):image;
 const w=src.width,h=src.height;
 const canvas=document.createElement('canvas');
 canvas.width=w;canvas.height=h;
 const ctx=canvas.getContext('2d',{willReadFrequently:true});
 ctx.fillStyle='white';ctx.fillRect(0,0,w,h);ctx.drawImage(src,0,0);
 if(image instanceof Blob)src.close();
 const p=ctx.getImageData(0,0,w,h).data;
 const rows=new Uint32Array(h),cols=new Uint32Array(w);
 for(let y=0,k=0;y<h;y++)for(let x=0;x<w;x++,k+=4){
   if(p[k]+p[k+1]+p[k+2]<435){rows[y]++;cols[x]++;}
 }
 // Erase only narrow, continuous rules. Broad bands may be coloured shifts.
 function remove(hist,span,vertical){
   for(let a=0;a<hist.length;a++){
     if(hist[a]<span*.67)continue;
     let b=a+1;
     while(b<hist.length&&hist[b]>=span*.67)b++;
     if(b-a<=Math.max(4,hist.length*.012)){
       if(vertical)ctx.fillRect(a-1,0,b-a+2,h);
       else ctx.fillRect(0,a-1,w,b-a+2);
     }
     a=b-1;
   }
 }
 remove(rows,w,false);remove(cols,h,true);
 return canvas;
}
// Se carga solo al elegir una foto o PDF. El documento nunca se envía al servidor.
window.calendarReadRoster=async(bytes,pdf,table=false,tiles=0)=>{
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
   image=await cleanRoster(image);
   if(tiles){
     if(pdf||!Number.isInteger(tiles)||tiles<1||tiles>31||image.width!==96*tiles||image.height!==96)throw Error('Cuadrícula no válida');
     const cells=[],uncertain=[];
     await worker.setParameters({tessedit_pageseg_mode:'7'});
     for(let i=0;i<tiles;i++){
       const {data}=await worker.recognize(image,{rectangle:{left:i*96,top:0,width:96,height:96}});
       const code=data.text.replace(/\s/g,'').toUpperCase();
       cells.push([data.confidence>=50&&code?code:'?',i*96+48,48,60,data.confidence]);
       if(cells[i][0]==='?')uncertain.push(i);
     }
     await worker.setParameters({tessedit_pageseg_mode:'10'});
     for(const i of uncertain){
       const tile=document.createElement('canvas');
       tile.width=tile.height=96;
       const ctx=tile.getContext('2d');
       ctx.fillStyle='white';ctx.fillRect(0,0,96,96);
       ctx.drawImage(image,96*i,0,96,96,16,16,64,64);
       const {data}=await worker.recognize(tile);
       if(data.confidence>=65 && /^[A-Z0-9]$/i.test(data.text.trim())){
         cells[i][0]=data.text.trim().toUpperCase();
         cells[i][4]=data.confidence;
       }
     }
     // A repeated glyph is a suggestion only. The wizard requires confirmation.
     const pixels=image.getContext('2d').getImageData(0,0,image.width,96).data;
     const masks=cells.map((_,i)=>{
       const mask=new Uint8Array(96*96);
       for(let y=0;y<96;y++)for(let x=0;x<96;x++){
         mask[y*96+x]=pixels[4*(y*image.width+i*96+x)]<140?1:0;
       }
       return mask;
     });
     for(const i of uncertain){
       if(cells[i][0]!=='?')continue;
       const similar=[];
       for(let j=0;j<tiles;j++){
         if(cells[j][4]<80||cells[j][0]==='?')continue;
         let union=0,common=0;
         for(let p=0;p<masks[i].length;p++){
           union+=masks[i][p]|masks[j][p];
           common+=masks[i][p]&masks[j][p];
         }
         if(union>100&&common/union>.9)similar.push(cells[j][0]);
       }
       if(similar.length>=2&&new Set(similar).size===1){
         cells[i][0]=similar[0];cells[i][4]=0;
       }
     }
     image.width=image.height=0;
     return cells;
   }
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
   // Fit the day axis from consecutive labels, including partial months.
   const days=words.filter(w=>/^\d{1,2}$/.test(w[0])&&+w[0]>=1&&+w[0]<=31);
   let header, pitch, last=0;
   for(const a of days){
     const peers=days.filter(q=>Math.abs(q[2]-a[2])<a[3]*.55 && q[1]>a[1] && +q[0]>+a[0]);
     if(peers.length<2)continue;
     const steps=peers.map(q=>(q[1]-a[1])/(+q[0]-+a[0])).sort((a,b)=>a-b);
     const step=steps[Math.floor(steps.length/2)];
     const anchors=peers.filter(q=>Math.abs(q[1]-a[1]-(+q[0]-+a[0])*step)<step*.28);
     const span=Math.max(...anchors.map(q=>+q[0]))-Number(a[0])+1;
     if(span>last && anchors.length+1>=span*.75 && step>=10){
       header=a;pitch=step;last=span;
     }
   }
   if(header){
     const tile=document.createElement('canvas'),ctx=tile.getContext('2d');
     const pixels=image.getContext('2d').getImageData(0,0,image.width,image.height).data;
     await worker.setParameters({tessedit_pageseg_mode:'10'});
     const memo=new Map();
     let budget=180;
     if(last>=3){
       const rows=[];
       for(const w of words){
         if(w[1]<header[1]-pitch*.45||w[2]<header[2]+header[3]*.7||w[3]<6)continue;
         let row=rows.find(r=>Math.abs(r[0][2]-w[2])<header[3]*.55);
         if(!row){row=[];rows.push(row);}
         row.push(w);
       }
       for(const row of rows){
         if(row.length<2||budget<=0||row.some(w=>w[1]>header[1]+(last-.45)*pitch))continue;
         const median=arr=>arr.sort((a,b)=>a-b)[Math.floor(arr.length/2)];
         const y=median(row.map(w=>w[2])),h=median(row.map(w=>w[3]));
         const t=Math.max(0,Math.floor(y-h*.72)),b=Math.min(image.height,Math.ceil(y+h*.72));
         const original=row.map(w=>[...w]);
         const corrected=[];
         for(let day=1;day<=last;day++){
           const centre=header[1]+(day-1)*pitch;
           const left=Math.max(0,Math.floor(centre-pitch*.44)),right=Math.min(image.width,Math.ceil(centre+pitch*.44));
           const candidates=original.filter(w=>Math.abs(w[1]-centre)<pitch*.42&&
              (w[4]==null||(w[4]>left-pitch*.1&&w[6]<right+pitch*.1)));
           const fallback=candidates.length===1?candidates[0][0]:'?';
           const cell=[fallback,centre,y,h];
           corrected.push(cell);
           let min=right,max=left,top=b,bottom=t;
           for(let j=t;j<b;j++)for(let i=left;i<right;i++){
             const k=(j*image.width+i)*4;
             if(pixels[k]+pixels[k+1]+pixels[k+2]<435){
               min=Math.min(min,i);max=Math.max(max,i);top=Math.min(top,j);bottom=Math.max(bottom,j);
             }
           }
           const height=bottom-top+1,ink=max-min+1;
           if(ink<1||height<6||ink>height*1.25)continue;
           tile.width=tile.height=96;
           ctx.fillStyle='white';ctx.fillRect(0,0,96,96);
           const width=ink*48/height;
           ctx.drawImage(image,min,top,ink,height,48-width/2,24,width,48);
           const key=tile.toDataURL();
           if(!memo.has(key)){
             if(budget--<=0)continue;
             const {data:cell}=await worker.recognize(tile);
             memo.set(key,cell.confidence>=65?cell.text.trim():'');
           }
           const code=memo.get(key);
           if(/^[A-Z0-9]$/i.test(code)&& (fallback.length===1||ink<height*1.05))cell[0]=code;
         }
         if(corrected.filter(c=>c[0]!=='?').length>=last*.4){
           for(const w of row)w[0]='';
           words.push(...corrected);
         }
       }
     }
   }
   image.width=image.height=0;
   return words.length?words.filter(w=>w[0]).map(w=>w.slice(0,4)):data.text;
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
