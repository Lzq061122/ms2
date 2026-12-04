import {projectScreen} from "./optics.js";
const NS = "http://www.w3.org/2000/svg";
const assets = "../../shared/art/";
const resource=url=>window.fuiBundle?.[url]??url;
const screen = document.querySelector("#screen");
const layers = Object.fromEntries(["base","content","inputs","overlay"].map(id => [id,document.querySelector("#"+id)]));
const names = {head:"Sensor head",torso:"Main chassis",pelvis:"Pelvic frame",r_arm:"Right actuator",l_arm:"Left actuator",r_leg:"Right leg",l_leg:"Left leg",pack:"Drive pack",rifle:"Rifle",launcher:"Launcher",shield:"Shield"};
const indices = {head:"01",torso:"02",pelvis:"03",r_arm:"04",l_arm:"05",r_leg:"06",l_leg:"07",pack:"08",rifle:"09",launcher:"10",shield:"11"};
for(let i=1;i<=6;i++){names["fin"+i]="Remote unit "+String(i).padStart(2,"0");indices["fin"+i]=String(i+11);}
const tints = {ok:"#a4e9d2",limited:"#ffbf86",failed:"#ff738e"};
const resourceNames=["ENERGY","THERMAL","PROPELLANT"];
const state={case:"A",part:"r_arm",page:"status",frame:false,detail:false,auto:false,boot:0,shift:performance.now()};
const ui={detailX:752,alertStripe:false,extraMarker:false};
const options=new URLSearchParams(location.search);
if(options.has("perspective")){
 document.body.classList.add("projection");const align=()=>projectScreen(document.querySelector("main"));
 align();window.addEventListener("resize",align);
}
let fixture,regions,bootStart=performance.now(),lastCycle=performance.now(),hoverPart="";
const plates={};
const activePlate=()=>plates[state.frame?"frame":"armor"];
const frontBox={x:96,y:189,w:559,h:489};
const frontScale=Math.min(frontBox.w/720,frontBox.h/840);
const bodyBox={x:frontBox.x+(frontBox.w-720*frontScale)/2,y:frontBox.y,w:720*frontScale,h:840*frontScale};
const viewData=()=>fixture.states[state.case];
function el(tag,attrs={},parent=layers.content){
  const node=document.createElementNS(NS,tag);
  for(const [key,value] of Object.entries(attrs)) node.setAttribute(key,value);
  parent.append(node);
  return node;
}
function rect(x,y,w,h,fill,parent=layers.content,extra={}){return el("rect",{x,y,width:w,height:h,fill,...extra},parent);}
function path(d,style,parent=layers.content){return el("path",{d,...style},parent);}
function line(x1,y1,x2,y2,style="rule",p=layers.content){return el("line",{x1,y1,x2,y2,class:style},p);}
function txt(x,y,value,style="",extra={},p=layers.content){const n=el("text",{x,y,class:style,...extra},p);n.textContent=value;return n;}
// Each plate decodes once and keeps the same SVG image node across fixture, page and layer changes.
async function loadArt(){
 const defs=screen.querySelector("defs");
 await Promise.all(["front","frame","back","side","arm","rifle","launcher","shield","fin"].map(async key=>{
  const url=resource(assets+key+".png");
  const bitmap=new Image();bitmap.src=url;await bitmap.decode();
  const width=bitmap.naturalWidth,height=bitmap.naturalHeight;
  const symbol=el("symbol",{id:"art-"+key,viewBox:"0 0 "+width+" "+height,preserveAspectRatio:"xMidYMid meet"},defs);
  const plate=el("image",{x:0,y:0,width,height},symbol);
  const loaded=new Promise((resolve,reject)=>{
   plate.addEventListener("load",resolve,{once:true});plate.addEventListener("error",()=>reject(Error("Unreadable plate "+key)),{once:true});
  });
  plate.setAttribute("href",url);await loaded;
 }));
}
function img(key,x,y,w,h,parent=layers.content,attrs={}){return el("use",{href:"#art-"+key,x,y,width:w,height:h,"pointer-events":"none",...attrs},parent);}
function circle(x,y,r,attrs,parent=layers.content){return el("circle",{cx:x,cy:y,r,...attrs},parent);}
function act(id,label,x,y,w,h,fn,parent=layers.inputs){
 const n=el("g",{class:"action",role:"button",tabindex:"0","aria-label":label,"data-id":id},parent);
 rect(x,y,w,h,"transparent",n,{class:"hit"});const run=()=>{fn();render();screen.querySelector('[data-id="'+id+'"]')?.focus({preventScroll:true});};
 n.onclick=run;n.onkeydown=e=>{if(e.key==="Enter"||e.key===" "){e.preventDefault();run();}};
 return n;
}
function radial(x,y,r,a){const t=a*Math.PI/180;return [x+r*Math.cos(t),y+r*Math.sin(t)];}
function arc(x,y,r,a,b,color,width=2,p=layers.content){
 const start=radial(x,y,r,a),end=radial(x,y,r,b);
 return path("M"+start.join(" ")+"A"+r+" "+r+" 0 "+(b-a>180?1:0)+" 1 "+end.join(" "),{fill:"none",stroke:color,"stroke-width":width},p);
}
function collar(x,y,r,p){
 for(const [a,b] of [[201,244],[251,287],[294,341],[18,57],[66,112],[124,162]])arc(x,y,r,a,b,"#929bbe",2,p);
 for(let i=0;i<72;i++){const a=i*5;if(a>150&&a<205||a>335||a<15)continue;let l=i%3===0?8:3;
 const one=radial(x,y,r-4,a),two=radial(x,y,r-4-l,a);line(...one,...two,"fine",p);}
}
function item(id){return viewData().parts[id];}
function severity(){return Object.entries(viewData().parts).filter(([,v])=>v.status!=="ok");}
function mode(next){state.case=next;lastCycle=performance.now();state.shift=lastCycle;}
function select(id){state.part=id;state.detail=true;state.page="status";}
function nameFor(id){return names[id]||id;}
function fixedHeader(){
 const base=layers.base; base.replaceChildren();
 rect(0,0,1280,1024,"url(#ground)",base);
 path("M0 0H1280V8H0Z",{fill:"#9aabc8"},base);
 path("M28 30H135L154 48V102H28Z",{fill:"#accdbf"},base);
 txt(40,69,"FT–01","cond",{style:"fill:#18272c;font-size:39px"},base);
 txt(41,91,"FLIGHT TEST","eyebrow",{style:"fill:#23383c;font-size:14px;letter-spacing:1.3px"},base);
 txt(176,54,"FRAME TELEMETRY","eyebrow muted",{},base);
 txt(174,98,state.page==="status"?"Systems status":"Tactical display","section",{style:"font-size:51px;letter-spacing:-.8px"},base);
 for(const [idx,id] of ["status","tactical"].entries()){
 const x=795+idx*222,active=state.page===id;
 path("M"+x+" 51h196l-11 43H"+(x-11)+"Z",{fill:active?"#becce5":"#272c44",stroke:active?"#d9e5f1":"#555e7b"},base);
 txt(x+91,80,id.toUpperCase(),"key",{style:"fill:"+(active?"#192132":"#c8d1e8"),"text-anchor":"middle"},base);
 act("page-"+id,id+" page",x-7,48,200,49,()=>state.page=id);
 }
 line(28,123,1252,123,"rim",base);
}
function badge(x,y,condition,parent=layers.content){
 const color=tints[condition],g=el("g",{transform:"translate("+x+" "+y+")"},parent);
 if(condition==="ok"){circle(0,0,5,{fill:color},g);}
 else if(condition==="limited"){path("M0 -7 7 6H-7Z",{fill:"none",stroke:color,"stroke-width":2},g);}
 else{path("M-6 -6L6 6M6 -6L-6 6",{stroke:color,"stroke-width":3},g);}
}
function headerLabel(x,y,label,p=layers.content){
 path("M"+x+" "+(y-13)+"v7h12",{fill:"none",stroke:"#9eafc8","stroke-width":2},p);txt(x+24,y,label,"key",{},p);
}
function panelBody(){
 const p=layers.content;
 const {silhouettes,anchors}=activePlate();
 headerLabel(38,161,"Assembly map");
 txt(715,159,state.frame?"STRUCTURAL STUDY":"FRONTAL  /  ORTHO","eyebrow muted",{"text-anchor":"end"});
 const well=el("g",{"clip-path":"url(#aperture)"},p);
 rect(34,180,684,525,"url(#well)",well);rect(34,180,684,525,"url(#dots)",well);
 const cx=375,cy=438;
 for (const r of [103,171,215]) circle(cx,cy,r,{fill:"none",stroke:"#8895be",opacity:".17","stroke-dasharray":r===171?"2 8":"none"},well);
 collar(cx,cy,231,well);
 line(cx,180,cx,700,"fine",well);line(39,cy,718,cy,"fine",well);
 for(let j=0;j<10;j++){const y=220+j*45;line(45,y,j%3===0?66:55,y,"rim",well);}
 img(state.frame?"frame":"front",bodyBox.x,bodyBox.y,bodyBox.w,bodyBox.h,well);
 for(const [id,v] of Object.entries(viewData().parts)){
 const color=v.status!=="ok"?tints[v.status]:state.detail&&state.part===id?"#b9d8ff":null;
 if(!color||!silhouettes[id])continue;
 const svgImage=el("image",{href:silhouettes[id][color],x:bodyBox.x,y:bodyBox.y,width:bodyBox.w,height:bodyBox.h,opacity:v.status==="ok"?".68":".88"},well);
 svgImage.classList.add("part-highlight");
 }
 path("M36 214L70 180H678L717 218V652L668 702H85L36 653Z",{class:"rim"},p);
 txt(55,242,"R","small-key muted");txt(696,242,"L","small-key muted",{"text-anchor":"end"});
 const marked=(state.detail && anchors[state.part]?state.part:null) || severity().find(([key])=>anchors[key])?.[0] || "torso";
 const [anchorX,anchorY]=anchors[marked]||[375,400];
 const signal=item(marked),shade=signal.status==="ok"?"#b4c8da":tints[signal.status];
 const left=anchorX<400, end=left?59:685, y=anchorY-46, align=left?"start":"end";
 path("M"+anchorX+" "+anchorY+"l"+(left?-27:27)+" -46H"+end,{fill:"none",stroke:shade,"stroke-width":2});
 circle(anchorX,anchorY,5,{fill:"#272f45",stroke:shade,"stroke-width":2});
 txt(end,y-10,indices[marked]+"  /  "+(marked.endsWith("arm")?"ACTUATOR":nameFor(marked).toUpperCase()),"eyebrow",{"text-anchor":align,style:"fill:"+shade});
 const thumbnailX=left?612:111;
 for(const [i,view] of ["side","back"].entries()){
 const top=279+i*133;
 img(view,thumbnailX-48,top,96,99,p,{opacity:".57"});
 path("M"+(thumbnailX-35)+" "+(top+100)+"h70",{stroke:"#6c7998"});
 txt(thumbnailX,top+119,view==="side"?"LATERAL":"DORSAL","eyebrow subtle",{"text-anchor":"middle",style:"font-size:13px"});
 }
 txt(57,676,"BODY AXIS","eyebrow muted");
 const map=el("rect",{x:bodyBox.x,y:bodyBox.y,width:bodyBox.w,height:bodyBox.h,fill:"transparent",role:"img","aria-label":"Select a visible body part","data-id":"body-map",style:"cursor:crosshair"},layers.inputs);
 map.addEventListener("pointermove",e=>{const id=hitPart(e);if(id!==hoverPart){hoverPart=id;map.style.cursor=id?"pointer":"crosshair";}});
 map.addEventListener("click",e=>{const id=hitPart(e);if(id){select(id);render();}});
 const keys=[["armor","Armor",!state.frame],["frame","Structure",state.frame]];
 keys.forEach(([id,label,active],i)=>{const x=428+i*137;
 rect(x,660,128,34,active?"#b5c6da":"#242c43",p);txt(x+64,684,label,"small-key",{"text-anchor":"middle",style:"fill:"+(active?"#1b2535":"#c1cadf")});
 act(id,label+" layer",x,657,128,40,()=>state.frame=id==="frame");});
}
function hitPart(event){
 const maskPixels=activePlate()?.pixels;
 if(!maskPixels)return "";
 const pt=new DOMPoint(event.clientX,event.clientY).matrixTransform(screen.getScreenCTM().inverse());
 const x=Math.floor((pt.x-bodyBox.x)/bodyBox.w*maskPixels.width),y=Math.floor((pt.y-bodyBox.y)/bodyBox.h*maskPixels.height);
 if(x<0||y<0||x>=maskPixels.width||y>=maskPixels.height)return "";
 return pixelId(maskPixels.data,(y*maskPixels.width+x)*4);
}
let rgbMap={};
function pixelId(data,i){
 if(data[i+3]<128)return "";
 return rgbMap[(data[i]<<16)|(data[i+1]<<8)|data[i+2]]||"";
}
async function loadMask(layer){
 const im=new Image();im.src=resource(assets+(layer==="frame"?"frame_id":"front_id")+".png");await im.decode();
 const cv=document.createElement("canvas");cv.width=im.width;cv.height=im.height;const ctx=cv.getContext("2d",{willReadFrequently:true});
 ctx.drawImage(im,0,0);const pixels=ctx.getImageData(0,0,cv.width,cv.height);
 for(const [id,[r,g,b]] of Object.entries(regions))rgbMap[(r<<16)|(g<<8)|b]=id;
 const groups=Object.fromEntries(Object.keys(regions).map(id=>[id,[]]));
 const W=cv.width,H=cv.height;
 const indexMap=new Array(W*H);
 for(let i=0;i<indexMap.length;i++){const id=pixelId(pixels.data,i*4);indexMap[i]=id;if(id)groups[id].push(i);}
 const anchors={},silhouettes={};
 for(const [id,points] of Object.entries(groups)){
 if(!points.length)continue;
 const mx=points.reduce((n,k)=>n+k%W,0)/points.length,my=points.reduce((n,k)=>n+Math.floor(k/W),0)/points.length;
 let nearest=points[0],best=Infinity;
 for(const k of points){const d=(k%W-mx)**2+(Math.floor(k/W)-my)**2;if(d<best){best=d;nearest=k;}}
 anchors[id]=[bodyBox.x+(nearest%W+.5)/W*bodyBox.w,bodyBox.y+(Math.floor(nearest/W)+.5)/H*bodyBox.h];
 silhouettes[id]={};
 for(const hex of ["#b9d8ff",tints.limited,tints.failed]){
 const rgba=ctx.createImageData(W,H),n=parseInt(hex.slice(1),16);
 for(const k of points){
 const edge=indexMap[k-2]!==id||indexMap[k+2]!==id||indexMap[k-W*2]!==id||indexMap[k+W*2]!==id;
 const j=k*4;rgba.data[j]=n>>16;rgba.data[j+1]=(n>>8)&255;rgba.data[j+2]=n&255;
 rgba.data[j+3]=edge?250:(Math.floor(k/W)+k%W)%16<3?142:72;}
 ctx.putImageData(rgba,0,0);silhouettes[id][hex]=cv.toDataURL();}
 }
 plates[layer]={pixels,anchors,silhouettes};
}
function partMenu(){
 const p=layers.overlay,g=el("g",{},p);
 rect(741,174,508,508,"#181e32",g,{stroke:"#8996b5","stroke-width":2});
 txt(760,212,"Select assembly","section",{},g);
 const entries=Object.keys(viewData().parts);
 entries.forEach((id,i)=>{
 const x=758+(i%2)*240,y=229+Math.floor(i/2)*48;
 badge(x+10,y+20,item(id).status,g);txt(x+28,y+27,nameFor(id),"small-key",{},g);
 act("pick-"+id,"Select "+nameFor(id),x,y,233,42,()=>{select(id);state.menu=false;},g);});
 act("close-menu","Close part list",1150,182,78,38,()=>state.menu=false,g);
 txt(1223,208,"CLOSE","eyebrow muted",{"text-anchor":"end"},g);
}
const sampleTrail=[];
let previousSample=-1;
function rightPlate(){
 const base=layers.content;
 const p=el("g",{transform:"translate("+ui.detailX+" 0)"},base);
 headerLabel(0,161,state.detail?"Component diagnosis":"Component monitor",p);
 txt(489,160,"INDEX  ▾","eyebrow muted",{"text-anchor":"end"},p);
 act("part-index","Open part index",ui.detailX+386,128,110,45,()=>state.menu=!state.menu);
 const id=state.part,v=item(id),color=tints[v.status];
 path("M0 180H489V459L475 476H0Z",{fill:"#262a42",stroke:"#65718e"},p);
 rect(0,180,5,296,color,p);
 txt(18,214,"CHANNEL  "+indices[id],"eyebrow muted",{},p);
 const partTitle=txt(17,254,nameFor(id),"section",{style:"font-size:40px"},p);
 const titleLength=partTitle.getComputedTextLength();if(titleLength>244)partTitle.style.fontSize=(40*244/titleLength)+"px";
 const asset=id==="r_arm"?"arm":id.startsWith("fin")?"fin":["rifle","launcher","shield"].includes(id)?id:"side";
 const artLabel=asset==="side"?"PROFILE":asset==="arm"?"ACTUATOR":"MODULE";
 path("M273 193H473V370H273Z",{fill:"#1e2439"},p);
 circle(372,281,73,{fill:"none",stroke:"#586582","stroke-dasharray":"2 5"},p);
 line(271,281,475,281,"fine",p);line(372,198,372,365,"fine",p);
 img(asset,281,201,183,157,p);
 txt(472,392,artLabel+" VIEW","eyebrow subtle",{"text-anchor":"end"},p);
 const numeral=txt(18,341,String(v.value),"number",{style:"fill:"+color},p);
 txt(25+numeral.getComputedTextLength(),340,"%","key muted",{},p);
 txt(19,367,"AVAILABLE OUTPUT","eyebrow muted",{},p);
 badge(26,401,v.status,p);
 txt(45,409,v.effect,"key",{style:"fill:"+color},p);
 line(18,422,470,422,"fine",p);
 txt(19,454,"OUTPUT   /   5 s","eyebrow muted",{},p);
 path("",{id:"history",fill:"none",stroke:color,"stroke-width":2},p);
 line(193,457,469,457,"fine",p);
 const metrics=[viewData().energy,viewData().temp,viewData().propellant];
 headerLabel(0,524,"Bus telemetry",p);
 for(const [i,v] of metrics.entries()){
 const x=0+i*166;
 txt(x,563,resourceNames[i],"eyebrow muted",{},p);
 const amount=txt(x,617,v,"section",{style:"font-size:50px"},p);
 txt(x+6+amount.getComputedTextLength(),615,i===1?"°C":"%","key muted",{},p);
 for(let j=0;j<12;j++)rect(x+j*11.5,639,8,12,j<Math.round(v/100*12)?"#a8c8c5":"#3e465e",p);
 }
 const faults=severity();const other=faults.filter(([key])=>key!==id);
 badge(7,683,other.length?other.some(([,q])=>q.status==="failed")?"failed":"limited":"ok",p);
 txt(23,689,other.length?other.map(([key,data])=>nameFor(key)+"  /  "+data.effect).join(" + "):faults.length?"OTHER CHANNELS NOMINAL":"ALL CHANNELS NOMINAL","eyebrow muted",{style:"font-size:16px"},p);
 if(ui.alertStripe&&v.status!=="ok")path("M18 418H470",{stroke:color,"stroke-width":4,"stroke-dasharray":"9 4"},p);
}
function payload(){
 line(36,719,1244,719,"rim");
 headerLabel(38,757,"Stores");headerLabel(638,757,"Remote array");
 const armament=["rifle","launcher","shield"];
 const shelf="#505975";
 path("M36 783v91l13 13h554M638 783v91l13 13h589",{fill:"none",stroke:shelf,"stroke-width":2});
 armament.forEach((id,i)=>{
 const x=42+i*194,v=item(id),sel=state.detail&&id===state.part;
 if(sel)rect(x,774,177,108,"#30384e");
 if(i)line(x-4,800,x-4,872,"fine");
 img(id,x+9,780,146,55);badge(x+14,862,v.status);
 txt(x+29,870,nameFor(id),"key");
 act("select-"+id,nameFor(id),x,774,175,106,()=>select(id));
 });
 for(let i=1;i<=6;i++){
 const id="fin"+i,v=item(id),x=647+(i-1)*101,selected=id===state.part;
 if(selected||v.status!=="ok")path("M"+(x+8)+" 775h79v103h-87v-95Z",{fill:selected?"#374157":"#382d40",stroke:v.status!=="ok"?tints[v.status]:"#9baac8"});
 else if(i>1)line(x-5,800,x-5,870,"fine");
 img("fin",x+13,780,53,55,layers.content,{opacity:v.status==="ok"&&!selected?".69":"1"});
 badge(x+13,860,v.status);txt(x+26,868,String(i).padStart(2,"0"),"key "+(v.status==="ok"&&!selected?"muted":""));
 act("select-"+id,nameFor(id),x-1,774,90,106,()=>select(id));
 }

}
function timeline(){
 const p=layers.content;rect(0,916,1280,108,"#141a2c");
 line(28,916,1252,916,"rim");
 txt(38,953,"TEST SEQUENCE","eyebrow muted");
 txt(37,993,"Fixture "+state.case,"section");
 ["A","B","C","D"].forEach((id,i)=>{
 const x=228+i*158,active=id===state.case;
 if(active)path("M"+x+" 941h145v54H"+x+"Z",{fill:"#b6c5de"});
 else{line(x,993,x+145,993,"fine");}txt(x+11,978,id,"section",{style:"fill:"+(active?"#20293a":"#b1bad1")});
 txt(x+42,975,["Ready","Limited","Failure","Restore"][i],"small-key",{style:"fill:"+(active?"#20293a":"#b1bad1")});
 act("case-"+id,"Fixture "+id,x,938,145,59,()=>{state.auto=false;mode(id);});
 });
 const x=891;rect(x,941,176,54,state.auto?"#35544f":"#242c40");txt(x+88,976,state.auto?"■  Stop cycle":"▶  Auto cycle","small-key",{"text-anchor":"middle"});
 act("auto","Toggle automatic cycle",x,938,176,59,()=>{state.auto=!state.auto;lastCycle=performance.now();});
 txt(1239,975,"↻   Self-test","small-key muted",{"text-anchor":"end"});
 act("reboot","Restart self-test",1101,939,150,57,()=>{state.menu=false;state.boot=0;bootStart=performance.now();});
 if(state.auto)rect(228,1002,0,3,"#a4e9d2",p,{id:"progress"});
 if(ui.extraMarker){badge(1106,926,"limited");txt(1122,931,"CAL","eyebrow muted");}
}
function tactical(){
 headerLabel(38,161,"Remote-unit field");
 txt(706,161,"RELATIVE POSITION  /  SIM","eyebrow muted",{"text-anchor":"end"});
 const cx=375,cy=438;
 path("M36 214L70 180H678L717 218V652L668 702H85L36 653Z",{fill:"url(#well)",class:"rim"});
 for(const r of [55,109,164,214])circle(cx,cy,r,{class:"fine"});
 for(let i=0;i<12;i++){const a=i*30;const inner=radial(cx,cy,34,a),outer=radial(cx,cy,214,a);line(...inner,...outer,"fine");}
 collar(cx,cy,232,layers.content);
 const rotor=el("g",{transform:"translate("+cx+" "+cy+")"});const sweep=el("g",{class:"scanline"},rotor);
 path("M0 0L-32 -208Q-18 -214 0 -212Z",{fill:"#a7d7c3",opacity:".13"},sweep);line(0,0,0,-212,"rim",sweep);
 for(let i=0;i<6;i++){const id="fin"+(i+1),v=item(id),[x,y]=radial(cx,cy,[128,166,82,122,182,97][i],[-64,-13,32,99,169,227][i]);
 badge(x,y,v.status);circle(x,y,11,{fill:"none",stroke:tints[v.status]});txt(x+17,y+6,String(i+1).padStart(2,"0"),"small-key");act("plot-"+id,"Inspect "+nameFor(id),x-16,y-17,65,37,()=>select(id));}
 path("M375 424l10 24-10-5-10 5Z",{fill:"#dce9fa"});txt(54,676,"LOCAL FRAME","eyebrow muted");
 rightPlate();
}
function bootFrame(){
 const elapsed=(performance.now()-bootStart)/1000, duration=2.25;
 if(elapsed>=duration){state.boot=1;render();return;}
 const p=layers.overlay;p.replaceChildren();rect(0,0,1280,1024,"#14192a",p);
 txt(140,294,"FT–01   /   ONBOARD SYSTEMS","eyebrow muted",{},p);
 txt(135,402,"Self-test","section",{style:"font-size:96px"},p);
 const steps=["Display raster","Assembly map","Telemetry channels","Remote bus"];
 steps.forEach((s,i)=>{const t=elapsed/duration*4-i,done=t>=1;
 txt(143,478+i*62,("0"+(i+1))+"     "+s,"key",{style:"fill:"+(t>=0?"#dce5f6":"#717d98")},p);
 txt(1090,478+i*62,done?"PASS":t>=0?"TEST":"WAIT","small-key "+(done?"ok":"muted"),{"text-anchor":"end"},p);
 line(142,494+i*62,1090,494+i*62,"fine",p);});
 rect(141,746,950,4,"#454f69",p);rect(141,746,950*elapsed/duration,4,"#afd8c9",p);
 txt(1090,817,"Skip self-test  →","key",{"text-anchor":"end"},p);
 act("skip","Skip self-test",866,770,239,70,()=>state.boot=1,p);
}
function render(){
 layers.inputs.replaceChildren();layers.content.replaceChildren();layers.overlay.replaceChildren();
 fixedHeader();
 if(state.page==="status"){panelBody();rightPlate();}else{tactical();}
 payload();timeline();if(state.menu)partMenu();if(!state.boot)bootFrame();
 screen.dataset.case=state.case;screen.dataset.part=state.part;screen.dataset.page=state.page;screen.dataset.layer=state.frame?"structure":"armor";
}
function tick(now){
 if(activePlate()&&fixture&&now-previousSample>95){
 previousSample=now;const row=viewData().parts;
 sampleTrail.push({at:now,row});while(sampleTrail.length&&sampleTrail[0].at<now-5100)sampleTrail.shift();
 const history=document.querySelector("#history");
 if(history&&sampleTrail.length>1){
 const coords=sampleTrail.map(({at,row})=>[Math.max(193,469-(now-at)*276/5000),457-row[state.part].value*.23]);
 history.setAttribute("d","M"+coords.map(pt=>pt.map(v=>v.toFixed(1)).join(" ")).join("L"));
 }
 const progress=document.querySelector("#progress");if(progress)progress.setAttribute("width",Math.min(619,(now-lastCycle)/3800*619));
 }
 if(!state.boot)bootFrame();
 else if(state.auto&&now-lastCycle>=3800){mode("ABCD"[("ABCD".indexOf(state.case)+1)%4]);render();}
 requestAnimationFrame(tick);
}
document.addEventListener("keydown",e=>{
 if(e.key==="Escape"){state.menu=false;state.boot=1;render();}
 if(!e.ctrlKey&&!e.altKey&&["1","2","3","4"].includes(e.key)){state.auto=false;mode("ABCD"[Number(e.key)-1]);render();}
});
async function load(){
 [fixture,regions]=await Promise.all(["../../shared/fixture.json",assets+"regions.json"].map(async url=>{
 const response=await fetch(resource(url));if(!response.ok)throw Error("Unavailable "+url);return response.json();}));
 await Promise.all([loadArt(),loadMask("armor"),loadMask("frame"),document.fonts.load("600 24px Condensed"),document.fonts.load("20px Barlow")]);
 bootStart=performance.now();render();screen.dataset.ready="true";requestAnimationFrame(tick);
}
load().catch(error=>{txt(52,130,"Display unavailable","section",{},layers.overlay);txt(52,176,error.message,"muted",{},layers.overlay);console.error(error);});

