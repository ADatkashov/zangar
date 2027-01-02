const zlib=require('zlib');
// decode 8-bit RGB/RGBA non-interlaced PNG (playwright output) to grayscale
module.exports=function(buf){let o=8,w,h,ct;const idat=[];while(o<buf.length){const n=buf.readUInt32BE(o),t=buf.toString('ascii',o+4,o+8),d=buf.subarray(o+8,o+8+n);if(t==='IHDR'){w=d.readUInt32BE(0);h=d.readUInt32BE(4);ct=d[9]}else if(t==='IDAT')idat.push(d);o+=12+n}
const bpp=ct===6?4:3,raw=zlib.inflateSync(Buffer.concat(idat)),st=w*bpp,cur=Buffer.alloc(st),prev=Buffer.alloc(st),g=new Uint8Array(w*h);
for(let y=0;y<h;y++){const f=raw[y*(st+1)];raw.copy(cur,0,y*(st+1)+1,(y+1)*(st+1));
for(let i=0;i<st;i++){const a=i>=bpp?cur[i-bpp]:0,b=prev[i],c=i>=bpp?prev[i-bpp]:0;let p=0;if(f===1)p=a;else if(f===2)p=b;else if(f===3)p=(a+b)>>1;else if(f===4){const q=a+b-c,pa=Math.abs(q-a),pb=Math.abs(q-b),pc=Math.abs(q-c);p=pa<=pb&&pa<=pc?a:pb<=pc?b:c}cur[i]=(cur[i]+p)&255}
for(let x=0;x<w;x++)g[y*w+x]=(cur[x*bpp]*77+cur[x*bpp+1]*150+cur[x*bpp+2]*29)>>8;cur.copy(prev)}
return {w,h,g}};
