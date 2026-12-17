// Pass a PixelFX checkout at 5294518ce7c72e48b6100a744596e0acf57f2826.
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { writeFileSync } from 'node:fs';
const lib = pathToFileURL(resolve(process.argv[2], 'tools/lib/fxlib.mjs'));
const { loadEffect, renderFrames } = await import(lib);
const fx = await loadEffect('moves/sword-combo');
const result = renderFrames(fx, { bg: 'none', actor: false, fps: 30 });
const { encodePNG } = await import(new URL('png.mjs',lib));
// Sample each strike independently. Column 4 coincides with projectile release.
// Subtract the demo actor's forward steps so the joystick owns displacement.
const samples = [
  [-1,-1,0,1,2,2,3,4,6,8,10,13],
  [-1,-1,15,16,17,18,19,20,21,23,26,29],
  [31,33,36,39,41,41,42,43,46,49,53,58]
];
const cell = 80, width = 12*cell, height = 3*cell;
const pixels = new Uint8Array(width*height*4);
for (let stage=0; stage<3; stage++) {
  samples[stage].forEach((frame,col) => {
    if (frame<0) return;
    const source = result.frames[frame].clear;
    for (let y=0;y<cell;y++) for (let x=0;x<cell;x++) {
      const dx=(x-40)*2.5, dy=(y-40)*2.5;
      const u=Math.round(72+stage*10+dx);
      const v=Math.round(105+dy);
      if (u<0 || v<0 || u>=result.w || v>=result.h) continue;
      const start=(v*result.w+u)*4;
      pixels.set(source.subarray(start,start+4),((cell*stage+y)*width+col*cell+x)*4);
    }
  });
}
writeFileSync(new URL('../godot/fx/sword-combo.png',import.meta.url),encodePNG(width,height,pixels));
