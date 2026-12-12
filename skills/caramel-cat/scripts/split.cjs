const fs=require('fs'),ex=require('child_process').execFileSync
const mag=(args,input)=>ex('magick',args,{input,maxBuffer:64e6})
const [path,plan,out]=process.argv.slice(2), {cols,rows,names,reverse,key,threshold=72}=JSON.parse(fs.readFileSync(plan))
const [w,h]=mag(['identify','-format','%w %h',path]).toString().split(' ').map(Number)
if(w*h>14e6||!w||!h)throw Error('Image size unsupported')
const px=mag([path,'-depth','8','rgba:-']),seen=Buffer.alloc(w*h),queue=new Int32Array(w*h),parts=[]
function push(k){if(!seen[k]&&px[4*k+3]>=threshold){seen[k]=1;queue[N++]=k}}
let N
for(let i=0;i<w*h;i++){
 if(seen[i]||px[i*4+3]<threshold)continue
 let l=w,r=0,t=h,b=0;N=0;push(i)
 for(let j=0;j<N;j++){
  const k=queue[j],x=k%w,y=Math.floor(k/w)
  l=Math.min(x,l);r=Math.max(r,x);t=Math.min(y,t);b=Math.max(y,b)
  if(x>0)push(k-1);if(x<w-1)push(k+1);if(y>0)push(k-w);if(y<h-1)push(k+w)
 }
 if(N>Math.max(60,0.004*w*h/(cols*rows)))parts.push({l,r,t,b,w:r-l+1,h:b-t+1,ids:queue.slice(0,N)})
}
parts.sort((a,b)=>a.t+a.b-b.t-b.b)
if(parts.length!==cols*rows || parts.some(f=>f.l<2||f.r>=w-2||f.t<2||f.b>=h-2))throw Error('Need '+cols*rows+' separated full silhouettes. Observed '+parts.length+'. Inspect cropped edges, alpha, bowls and tails.')
for(let j=0;j<parts.length;j+=cols)parts.splice(j,cols,...parts.slice(j,j+cols).sort((a,b)=>a.l-b.l))
const scale=Math.min(181/Math.max(...parts.map(f=>f.w)),181/Math.max(...parts.map(f=>f.h)))
const ground=/^(food|water)/.test(key)?198:193
const centers=[]
for(let [i,f] of parts.entries()){
 let raw=Buffer.alloc(f.w*f.h*4),x=0,y=0,total=0
 for(let j of f.ids){
  const xx=j%w-f.l,yy=Math.floor(j/w)-f.t
  raw.writeUInt32LE(px.readUInt32LE(j*4),(yy*f.w+xx)*4)
  const a=px[j*4+3];x+=xx*a;y+=yy*a;total+=a
 }
 let ww=Math.round(f.w*scale),hh=Math.round(f.h*scale),cx=x/total*scale,cy=y/total*scale
 let left=ground===198?6:key==='jump'?85-cx:key==='dash'?104-cx:(192-ww)/2
 left=Math.max(5,Math.min(187-ww,Math.round(left)))
 let bottom=ground
 if(key==='knead')bottom+=[-2,0,5,7,7,-2,-2,-2,5,7,-1,-2][i]
 mag(['-size',f.w+'x'+f.h,'-depth','8','rgba:-','-filter','Lanczos','-resize',ww+'x'+hh+'!','-gravity','northwest','-background','none','-extent','192x208-'+left+'-'+(bottom-hh),'+repage','-strip','PNG32:'+out+'/'+names[i]],raw)
 centers.push([left+cx,bottom-hh+cy])
 if(reverse)mag([out+'/'+names[i],'-flop',out+'/'+reverse[i]])
}
fs.writeFileSync(plan+'.centers',JSON.stringify(centers))
