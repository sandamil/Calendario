import {mkdirSync,copyFileSync} from 'node:fs';
const root=new URL('node_modules/',import.meta.url);
const dest=new URL('../../build/web/reader/',import.meta.url);
mkdirSync(dest,{recursive:true});
for(const f of [
'pdfjs-dist/build/pdf.min.mjs','pdfjs-dist/build/pdf.worker.min.mjs',
'tesseract.js/dist/tesseract.esm.min.js','tesseract.js/dist/worker.min.js',
'tesseract.js/dist/worker.min.js.LICENSE.txt','tesseract.js/dist/tesseract.min.js.LICENSE.txt',
'tesseract.js-core/tesseract-core-lstm.wasm.js',
'@tesseract.js-data/spa/4.0.0_best_int/spa.traineddata.gz',
'pdfjs-dist/LICENSE','tesseract.js/LICENSE.md','tesseract.js-core/LICENSE']){
 const name=f.includes('/LICENSE')?f.replace('/','-'):f.split('/').at(-1);
 copyFileSync(new URL(f,root),new URL(name,dest));
}
