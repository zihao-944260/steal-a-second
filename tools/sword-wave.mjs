// Adapted from PixelFX melee/sword-slash (Patch / Hugo Duprez, MIT).
// Pass a checkout of 5294518ce7c72e48b6100a744596e0acf57f2826 as argument.
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {writeFileSync} from 'node:fs';
const root = pathToFileURL(resolve(process.argv[2])+'/');
const {meta} = await import(new URL('src/fx/melee/sword-slash.js',root));
const {encodePNG} = await import(new URL('tools/lib/png.mjs',root));
const colors = meta.options.palette.map(hex => [...Buffer.from(hex.slice(1),'hex')]);
const size = 64, width = size*8, height = size;
const rgba = new Uint8Array(width*height*4);
for (let frame=0;frame<8;frame++) {
  const phase = frame*Math.PI/4;
  for (let y=0;y<size;y++) for (let x=0;x<size;x++) {
    const u=x-32, v=y-32;
    const offset=(y*width+frame*size+x)*4;
    const put=(index,alpha)=>rgba.set([...colors[index],Math.round(alpha*255)],offset);
    // Leading edge is centered on the projectile, with two trailing arcs.
    const t=v/17, taper=1-t*t;
    const depth=2-u-14*t*t;
    const thickness=5.4+Math.sin(phase+t*4);
    if (Math.abs(t)<1.2 && Math.abs(depth)<10)
      put(3,0.58*Math.max(0,1-Math.abs(depth-1)/9)*Math.max(0,1-t*t/1.44));
    if (taper>0 && depth>=0 && depth<thickness*taper+0.8) {
      const q=depth/(thickness*taper+0.8);
      put(q<0.31?6:q<0.54?5:q<0.8?4:3,1);
    } else if (Math.abs(t)<0.85 && Math.abs(depth-8+3*t*t+Math.sin(phase))<1.2*taper) {
      put(4,0.9);
    } else if (Math.abs(t)<0.7 && Math.abs(depth-12+Math.cos(phase))<0.6) {
      put(3,0.64);
    }
    for(let i=0;i<9;i++) {
      const age=(frame+i*3)%8;
      const dy=Math.sin(i*17)*(9+age);
      if(Math.abs(v-dy)<0.6 && Math.abs(u+5+age*2+dy*dy/22)<1.9-age*0.14)
        put(i%2?4:5,1-age/9);
    }
  }
}
writeFileSync(new URL('../godot/fx/sword-wave.png',import.meta.url),encodePNG(width,height,rgba));
