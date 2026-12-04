// Perspective-only observation of the same flat 2.5 m × 2 m surface as the native test bench.
export function projectScreen(main){
 const width=main.clientWidth,height=main.clientHeight;
 const angle=deg=>deg*Math.PI/180,rx=angle(-3),ry=angle(-11);
 const dot=(a,b)=>a.reduce((n,v,i)=>n+v*b[i],0);
 const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
 const norm=a=>{const n=Math.hypot(...a);return a.map(v=>v/n);};
 const eye=[.38,.16,3.03],forward=norm(eye.map(v=>-v)),right=norm(cross(forward,[0,1,0])),up=cross(right,forward);
 const focal=height/(2*Math.tan(angle(46)/2));
 function homogeneous(sx,sy){
  const x=(sx/width-.5)*2.5,y=(.5-sy/height)*2;
  const pos=[x*Math.cos(ry)+y*Math.sin(rx)*Math.sin(ry),y*Math.cos(rx),-x*Math.sin(ry)+y*Math.sin(rx)*Math.cos(ry)].map((v,i)=>v-eye[i]);
  const z=dot(pos,forward);return [width*.5*z+focal*dot(pos,right),height*.5*z-focal*dot(pos,up),z];
 }
 const o=homogeneous(0,0),dx=homogeneous(1,0).map((v,i)=>v-o[i]),dy=homogeneous(0,1).map((v,i)=>v-o[i]);
 const matrix=[dx[0],dx[1],0,dx[2],dy[0],dy[1],0,dy[2],0,0,1,0,o[0],o[1],0,o[2]].map(v=>v/o[2]);
 main.style.transformOrigin="0 0";main.style.transform="matrix3d("+matrix.join(",")+")";
}
