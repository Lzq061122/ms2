/**
 * Run inside ego-browser nodejs. Caller supplies an existing task Page,
 * loopback URL and output directory. Isolated video capture lives in record.py.
 */
import {writeFile} from "node:fs/promises";
import {join} from "node:path";
const panelState=p=>p.evaluate(()=>Object.fromEntries(Object.entries(document.querySelector("#screen").dataset)));
const rim=async(p,width,height)=>p.cdp("Emulation.setDeviceMetricsOverride",{width,height,mobile:false,deviceScaleFactor:1});
const click=(p,id)=>p.click('[data-id="'+id+'"]');
const ready=p=>p.waitForFunction(()=>document.querySelector("#screen")?.dataset.ready==="true",undefined,{timeout:20000});
function assert(pass,description){if(!pass)throw Error(description);}
async function capture(p,file){
 const response=await p.cdp("Page.captureScreenshot",{format:"png",fromSurface:true});
 await writeFile(file,Buffer.from(response.data,"base64"));
}
export async function still(p,url,dir,name){
 await rim(p,1280,1024);await p.goto(url);await ready(p);
 await p.keyboard.press("Escape");await click(p,"case-B");
 await capture(p,join(dir,name));return await panelState(p);
}
export async function inspection(p,url,dir){
 const start=performance.now(),report={};
 await rim(p,1280,1024);await p.goto(url);await ready(p);
 report.loadToBootMs=Math.round(performance.now()-start);
 await p.keyboard.press("Escape");
 const fixture=await p.evaluate(async()=>await(await fetch("../../shared/fixture.json")).json());
 report.states={};
 report.userAgent=await p.evaluate(()=>navigator.userAgent);
 for(const key of "ABCD"){
 await click(p,"case-"+key);
 const data=await p.evaluate(()=>({screen:document.querySelector("#screen").dataset.case,value:document.querySelector("text.number")?.textContent,summary:document.querySelector("#content").textContent}));
 assert(data.screen===key&&data.value===String(fixture.states[key].parts.r_arm.value),"Fixture mismatch "+key);
 for(const key2 of ["energy","temp","propellant"])assert(data.summary.includes(String(fixture.states[key][key2])),"Missing metric");
 report.states[key]={arm:Number(data.value),effects:Object.entries(fixture.states[key].parts).filter(([,v])=>v.status!=="ok").map(([id,v])=>[id,v.effect])};
 await capture(p,join(dir,({A:"normal",B:"limited",C:"failure",D:"restored"})[key]+".png"));
 }
 await click(p,"case-C");
 report.picked=[];
 for(const id of Object.keys(fixture.states.C.parts)){
 await click(p,"part-index");await click(p,"pick-"+id);let d=await panelState(p);
 assert(d.part===id,"Part "+id);report.picked.push(id);
 }
 report.maskPicks=[];
 const targets=await p.evaluate(async()=>{
 const entry=document.querySelector('[data-id="body-map"]'),box=entry.getBBox(),matrix=entry.getScreenCTM();
 const regions=await(await fetch("../../shared/art/regions.json")).json();
 const im=new Image();im.src="../../shared/art/front_id.png";await im.decode();
 const c=document.createElement("canvas");c.width=im.width;c.height=im.height;const ctx=c.getContext("2d");
 ctx.drawImage(im,0,0);const bytes=ctx.getImageData(0,0,c.width,c.height).data;
 const inside=(x,y,rgb)=>{const i=(c.width*y+x)*4;return bytes[i+3]>127&&rgb.every((v,j)=>Math.abs(bytes[i+j]-v)<3);};
 return Object.entries(regions).map(([id,rgb])=>{
 for(let y=4;y<im.height-4;y+=2)for(let x=4;x<im.width-4;x+=2){
 if(![[0,0],[-3,0],[3,0],[0,-3],[0,3]].every(([dx,dy])=>inside(x+dx,y+dy,rgb)))continue;
 const point=new DOMPoint(box.x+(x+.5)/im.width*box.width,box.y+(y+.5)/im.height*box.height).matrixTransform(matrix);
 return [id,point.x,point.y];}
 throw Error("No point for "+id);});});
 for(const [id,x,y] of targets){
 await p.mouse.click(x,y,{label:"Select visible assembly"});assert((await panelState(p)).part===id,"Projection pick "+id);report.maskPicks.push(id);
 }
 await click(p,"part-index");await click(p,"pick-r_arm");
 await capture(p,join(dir,"diagnosis.png"));
 await click(p,"frame");assert((await panelState(p)).layer==="structure","Layer");
 await capture(p,join(dir,"structure.png"));await click(p,"armor");
 const boundary=await p.evaluate(()=>{const rect=document.querySelector('[data-id="body-map"]'),b=rect.getBBox(),pt=new DOMPoint(b.x+(158.5/720)*b.width,b.y+(379.5/840)*b.height).matrixTransform(rect.getScreenCTM());return [pt.x,pt.y];});
 await click(p,"part-index");await click(p,"pick-torso");await p.mouse.click(...boundary);
 assert((await panelState(p)).part==="r_arm","Armor gap probe must pick arm");
 await click(p,"frame");await click(p,"part-index");await click(p,"pick-torso");await p.mouse.click(...boundary);
 assert((await panelState(p)).part==="torso","Structure gap must not pick removed armor");
 report.removedArmorPixel={source:[158,379],armor:"r_arm",structure:"no pick (torso selection retained)"};
 await click(p,"armor");await click(p,"part-index");await click(p,"pick-r_arm");
 let then=performance.now();await click(p,"page-tactical");assert((await panelState(p)).page==="tactical","Page");report.pageSwitchActionToReadbackMs=Math.round(performance.now()-then);
 await capture(p,join(dir,"tactical.png"));await click(p,"page-status");
 await click(p,"case-A");await click(p,"auto");
 for(const key of "BCD")await p.waitForFunction(k=>document.querySelector("#screen").dataset.case===k,key,{timeout:6000});
 await click(p,"auto");report.autoCycle="A>B>C>D";
 await click(p,"case-B");
 report.frameTiming=await p.evaluate(()=>new Promise(resolve=>{
 const times=[];let start=performance.now(),prev=start;
 function sample(t){if(t>prev)times.push(t-prev);prev=t;if(t-start<2200){requestAnimationFrame(sample);return;}
 times.sort((a,b)=>a-b);resolve({samples:times.length,elapsedMs:t-start,meanFPS:times.length*1000/(t-start),p95Ms:times[Math.floor(times.length*.95)]});}
 requestAnimationFrame(sample);}));
 report.textBounds=await p.evaluate(()=>[...document.querySelectorAll("#screen text")].filter(n=>{const rect=n.getBoundingClientRect(),sw=document.querySelector("#screen").getBoundingClientRect();return rect.left<sw.left||rect.right>sw.right||rect.bottom>sw.bottom||rect.top<sw.top;}).map(n=>n.textContent));
 for(const width of [480,720]){await rim(p,1920,1080);await p.evaluate(w=>{const main=document.querySelector("main");const cssWidth=w*innerWidth/1920;main.style.width=cssWidth+"px";main.style.height=cssWidth*.8+"px";},width);
 await capture(p,join(dir,"read-"+width+".png"));}
 await rim(p,1280,1024);await p.goto(url+"?perspective");await ready(p);await p.keyboard.press("Escape");await click(p,"case-B");await capture(p,join(dir,"perspective.png"));
 await writeFile(join(dir,"runtime.json"),JSON.stringify(report,null,2));
 return report;
}
