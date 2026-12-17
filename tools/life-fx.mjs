// node tools/life-fx.mjs <PixelFX checkout at 5294518ce7c72e48b6100a744596e0acf57f2826>
// PixelFX (Patch / Hugo Duprez, MIT). Bake the player's own mask, never the demo actor.
import {execFileSync} from 'node:child_process';
import {writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL, fileURLToPath} from 'node:url';
const lib = pathToFileURL(resolve(process.argv[2], 'tools/lib/fxlib.mjs'));
const {loadEffect, renderFrames} = await import(lib);
const {encodePNG} = await import(new URL('png.mjs',lib));
const godot = process.env.GODOT_BIN || process.env.HOME+'/Applications/Godot-4.6.1.app/Contents/MacOS/Godot';
function readActor(...args) {
  const raw = execFileSync(godot, ['--headless','--path','godot','--script',
    fileURLToPath(new URL('life_actor.gd',import.meta.url)),'--',...args], {encoding:'utf8'});
  const actor = JSON.parse(raw.trim().split('\n').at(-1));
  actor.mask = {w:actor.w,h:actor.h,data:actor.pixels.map(Boolean)};
  return actor;
}
const actor = readActor();
const {hex} = await import(new URL('../../src/core/index.js',lib));
function glitchBody(pose) {
  return {...pose,pixels:pose.pixels.map(c=>c ? hex(c) : 0)};
}
// Hit flash uses the live pose shader for its body, so only bake rays and glow.
const burst = {...actor,chest:[0,-16],mask:{...actor.mask,data:actor.pixels.map(()=>false)}};
const sheets = [
  ['scifi/laser-grid',40],
  // Use the strongest continuous burst of the 72-frame Glitch loop.
  ['scifi/glitch',12,30,glitchBody(actor),51,'glitch'],
  ['scifi/glitch',12,30,glitchBody(readActor('--north')),51,'glitch-north'],
  ['scifi/scanner',48,15,actor], ['spawn/soul-rise',48,15,actor],
  ['ui/level-up',32,10,actor], ['impacts/hit-flash',15,30,burst],
  ...['slime','ghost','eyeball','flying-skull'].map(name=>['critters/'+name,24]),
  ['pickups/coin-spin',24], ['pickups/heart-pickup',24], ['pickups/crystal-shard',48],
  ['projectiles/plasma-shot',12], ['projectiles/laser-bolt',8],
];
for (const [id,count,fps,body,start=0,name=id.split('/')[1]] of sheets) {
  if (process.argv.includes('--gates') && !/^(glitch|laser-grid)/.test(name)) continue;
  if (process.argv.includes("--pickups") && !id.startsWith("pickups/")) continue;
  const fx = await loadEffect(id);
  const {w,h,frames} = renderFrames(fx,{actor:false,bg:'none',
    fps:fps ?? count/fx.meta.duration,options:body ? {actor:body} : {}});
  const width = w*8, height = h*Math.ceil(count/8);
  const rgba = new Uint8Array(width*height*4);
  for (let i=0;i<count;i++) {
    const frame = frames[start+i].clear;
    for (let y=0;y<h;y++) {
      const offset = ((Math.floor(i/8)*h+y)*width+(i%8)*w)*4;
      rgba.set(frame.subarray(y*w*4,(y+1)*w*4),offset);
    }
  }
  // Discard near-invisible glow and quantize its gradients for the mobile atlas.
  for (let i=0;i<rgba.length;i+=4) {
    if (rgba[i+3]<6) rgba.fill(0,i,i+4);
    else if (rgba[i+3]<250) {
      for (let j=i;j<i+4;j++) rgba[j]=Math.min(255,Math.round(rgba[j]/12)*12);
    }
  }
  writeFileSync(new URL('../godot/fx/'+name+'.png',import.meta.url),encodePNG(width,height,rgba));
}
