// World axes: along the bridge, across it towards camera, and vertical.
// A unit on either ground axis has the same projected length.
const ISO = {x:108, scale:.67, halfWidth:80, slope:.5}
function project(base:number,along:number,across=0,up=0){
  const forward=along*ISO.scale
  return {x:ISO.x+forward+across,y:base+(across-forward)*ISO.slope-up}
}
function drawStone(c:CanvasRenderingContext2D,base:number,travel:number,stone:HTMLImageElement){
  const span=540, w=ISO.halfWidth, s=ISO.slope
  const origin=project(base,0)
  c.save()
  c.translate(origin.x,origin.y)
  // Bridge atlas: the pavement is a horizontal plane, the arches a vertical one.
  for(let u=-(travel*ISO.scale)%span-span;u<390;u+=span){
    if(u+span < -ISO.x-w)continue
    c.save()
    c.transform(1,-s,1,s,u,-s*u)
    c.drawImage(stone,0,61,950,13,0,-w,span+1,13)
    for(let j=0;j<4;j++){
      c.drawImage(stone,0,81,950,29,0,-w+12+34*j,span+1,35)
    }
    c.drawImage(stone,0,110,950,10,0,w-12,span+1,12)
    c.restore()
    c.save()
    c.transform(1,-s,0,1,u+w,(w-u)*s)
    c.drawImage(stone,0,119,950,188,0,-1,span+1,192)
    c.restore()
  }
  c.restore()
}
