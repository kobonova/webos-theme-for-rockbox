// SPDX-License-Identifier: GPL-2.0-or-later
// Copyright 2026 kobonova
// Render the square-screen Pivot 1.1 skins from editable assets.
const fs=require("node:fs"),sharp=require("sharp"),ref=require("./layout.json")
const assetDir=require("node:path").resolve(__dirname,"../assets")
let dest='build/.rockbox/Pivot/v2/'
fs.mkdirSync(dest,{recursive:true})
const seen=new Set()
function bmp(w,h,raw){
 let stride=(3*w+3)&~3,n=54+stride*h,b=Buffer.alloc(n)
 b.write("BM");for(const [p,k] of [[2,n],[10,54],[14,40],[18,w],[22,h],[28,24],[34,stride*h]]) b.writeUInt32LE(k,p)
 b.writeUInt16LE(1,26)
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  let j=54+(h-1-y)*stride+3*x,k=(y*w+x)*3
  b[j]=raw[k+2];b[j+1]=raw[k+1];b[j+2]=raw[k]
 }
 return b
}
const def={plate:['#5b7076','#40565c','#354d51'],leaf:['#04170865','#00181013','#02150d99'],dark:['#0417086b','#00181008','#02150da1'],field:['#0922163b','#04120355','#02150da8'],green:['#0b21179c','#0a2217d3'],f:['#e6f1d9','#c2d9b7','#a0c39e'],glass:['#ffffff54','#fcffff21','#d7eee418','#526c5c2b','#273c2c59'],track:['#122529','#263d40'],fill:['#e5ffd8','#96c477'],off:['#465555','#819190'],on:['#528845','#a2c578'],dialog:['#f2f6f1','#b8c6c6'],metal:['#ffffff','#c4d1cf']}
const defs=Object.entries(def).map(([id,c])=>'<linearGradient id="'+id+'" x2="0" y2="1">'+c.map((v,i)=>'<stop offset="'+(c.length==5?[0,.44,.5,.93,1][i]:i/(c.length-1))+'" stop-color="'+v.slice(0,7)+'" stop-opacity="'+(v.length==9?parseInt(v.slice(7),16)/255:1)+'"/>').join("")+'</linearGradient>').join("")
function rect(x,y,w,h,r,fill,stroke="none",sw=1,opacity=1){return '<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" fill="'+(def[fill]?'url(#'+fill+')':fill)+'" stroke="'+stroke+'" stroke-width="'+sw+'" opacity="'+opacity+'"/>'}
const svg=(s,w=240,h=320)=>Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="'+w+'" height="'+h+'"><defs>'+defs+'</defs>'+s+'</svg>')
const layer=(input,left=0,top=0)=>({input,left:Math.round(left),top:Math.round(top)})
const circle=(cx,cy,r,c,stroke='none',sw=1)=>'<circle cx="'+cx+'" cy="'+cy+'" r="'+r+'" fill="'+c+'" stroke="'+stroke+'" stroke-width="'+sw+'"/>'
const art=async(k,x,y,w,h=w)=>{
 const alt={leaf:0,coral:768}
 if(k=='field')k=dest.endsWith('c/')?'coral':'leaf'
 if(k=='stones')k='disc'
 if(Object.hasOwn(alt,k)){
   let a=sharp(assetDir+'/wallpapers/'+k+'.png').resize(w,h,{fit:'cover'})
   return layer(await a.png().toBuffer(),x,y)
 }
 const controls={
  dial:svg(circle(86,86,81,'#0d191a80')+circle(86,83,79.5,'url(#track)','#a2b4b9',1.6)+circle(86,83,77,'none','#0a13186f',2),172,172),
  led:svg(circle(2,2,2,'#c3fa7a'),4,4),tick:svg(circle(2,2,2,'#dce8e7'),4,4),
  tinyLed:svg(rect(0,0,2,2,0,'#c3fa7a'),2,2),tiny:svg(rect(0,0,2,2,0,'#dce8e7'),2,2),
  sun:svg('<defs><radialGradient id="orb" cx=".43" cy=".3" r=".7"><stop stop-color="#fffbe6"/><stop offset="1" stop-color="#ffc35d"/></radialGradient></defs>'+circle(44,44,27.5,'url(#orb)','#ffebc1'),88,88),
  sunbeam:svg(circle(3,3,2.8,'#ffe3a9'),6,6),
  knob:svg(circle(10,11,9.5,'#10262970')+circle(10,9,8.8,'url(#metal)','#d8e3de'),20,20),
  toggle:svg(circle(11,11,10.5,'url(#metal)','#839394'),22,22),
 }
 if(controls[k])return layer(controls[k],x,y)
 const f=assetDir+'/icons/'+k+'.svg'
 seen.add(f)
 return layer(await sharp(f,{density:165}).resize(w,h,{fit:"contain",background:'#00000000'}).png().toBuffer(),x,y)
}

async function icon(k,x,y,w,h=w,d=2,blur=1.6){
 const im=await art(k,x,y,w,h)
 if(!blur)return [im]
 const pad=Math.ceil(blur*2)
 const sh=await sharp(im.input).ensureAlpha().extend({top:pad,bottom:pad,right:pad,left:pad,background:'#00000000'}).linear([0,0,0,.34],[0,0,0,0]).blur(blur).png().toBuffer()
 return [layer(sh,x-pad,y-pad+d),im]
}
const comp=(b,l)=>sharp(b).composite(l.flat()).png().toBuffer()
const crop=(b,left,top,width,height)=>sharp(b).extract({left,top,width,height}).png().toBuffer()
const save=async(n,b,l=[])=>{
 let a=await comp(b,l)
 let {data,info}=await sharp(a).flatten({background:"#ff00ff"}).removeAlpha().raw().toBuffer({resolveWithObject:true})
 // Decorrelate RGB565 banding on the long blue-grey gradients.
 if(info.width==240 || n=='lit'){
   for(let y=0;y<info.height;y++)for(let x=0;x<info.width;x++){
     const jitter=((Math.sin((x+1)*12.9898+(y+4)*78.233)*43758.5453)%1)
     for(let c=0;c<3;c++){let k=(y*info.width+x)*3+c;data[k]=Math.min(255,Math.max(0,Math.round(data[k]+(c==1?2:4)*jitter)))}
   }
 }
 fs.writeFileSync(dest+n+'.bmp',bmp(info.width,info.height,data))
 return a
}
const bars=rect(0,0,240,22,0,"#0c1817","none",0,.74)+rect(0,296,240,24,0,"#071d17","none",0,.85)+[80,160].map(x=>rect(x,303,1,10,0,"#ffffff","none",0,.21)).join("")
const surround=(t)=>rect(0,0,240,320,0,t)+bars
const card=rect(7.5,28.5,225,266,17.5,'plate','#ffffff3d')+rect(20,30,200,1,0,'#daeef338')
const tray=rect(9.5,29.5,221,262,16.5,'green','#ffffff4a')
const focus=rect(21.5,0.5,197,31,6.5,'f','#f5ffeb99')
const action=rect(36.5,234.5,167,36,8,'f','#f5ffeb99')
const button=(x,y,w,h,sel)=>rect(x+.5,y+.5,w-1,h-1,9,sel?'f':'glass','#ffffff80')
async function run(isCoral){
 let leaf=(await art(isCoral?'coral':'leaf',0,0,240,320)).input
 let win=await save('win',leaf,[layer(svg(surround('dark')+card))])
 let glass=await comp(leaf,[layer(svg(surround('leaf')+tray))])
 for(const [n,id,header,icons] of [['tools',24,'palm',['photos','palm','clock','watch']],['files',25,null,['music','books','disc','photos']],['plugins',27,null,['clock','watch','books','palm']],['prefs',30,'sound'],['sound',31,'sound'],['display',34,'lock']]){
  const slots=ref[id].slots.filter(x=>x[0].startsWith("选项 "))
  const bg=header?glass:win
  let layers=header?[await icon(header,22,39,49,49,2,2)]:[]
  if(icons)for(let i=0;i<icons.length;i++){
   let y=slots[i][2];let a=await icon(icons[i],29,y+2,28,28,1,1)
   layers.push(a)
   let hi=await comp(bg,[layer(svg(focus,240,32),0,y),a])
   await save(n+(i+1),await crop(hi,21,y,198,32))
  }
  await save(n,bg,layers)
 }
 await save("selector",await crop(await comp(win,[layer(svg(focus,240,32),0,100)]),21,100,198,32))
 await save("glassfocus",await crop(await comp(glass,[layer(svg(focus,240,32),0,100)]),21,100,198,32))
 const field=await sharp(leaf).blur(3.4).png().toBuffer()
 await save("time",field,[layer(svg(surround('field')+rect(36.5,231.5,167,38,18,'glass','#ffffffab')))])
 const dial=await art(ref[29].img.img,34,72)
 const marks=ref[29].slots.filter(x=>x[0]=='刻度')
 const ticks=async(on)=>await Promise.all(marks.map(([,x,y,w])=>art((on?ref[52]:ref[29]).img[w==4?'img1':'img2'],x,y)))
 const face=await save('watch',win,[dial,await ticks(false)])
 await save('lit',await crop(await comp(win,[dial,await ticks(true)]),48,82,144,146))
 let sl=await comp(win,[layer(svg(rect(22.5,217.5,195,7,3.5,'track','#0000007a',.5)))])
 await save('volume',sl,[await icon('sound',79,77,82,82,4,4)])
 const lights=ref[39].slots.filter(x=>x[0]=='照度')
 await save('brightness',sl,[await art(ref[39].img.img,76,73),await Promise.all(lights.map(([,x,y])=>art(ref[39].img.img1,x,y)))])
 const fg=await comp(sl,[layer(svg(rect(23,218,194,6,3,'fill')))])
 await save('bar',await crop(fg,23,218,194,6))
 await save('knob',await crop(await comp(sl,[layer(svg(rect(23,218,105,6,0,'fill'))),await art(ref[39].img.img2,118,212)]),118,212,20,20))
 await save('sleep',win,[await icon('clock',80,84,80)])
 for(const n of ['on','off']){
  const toggle=await comp(win,[layer(svg(rect(163.5,41.5,50,23,12,n,'#13202280'))),await art(ref[38].img.img,n==='on'?191:163,42)])
  await save(n,await crop(toggle,162,40,54,28))
 }
 await save('about',win,[await icon('info',88,73,64)])
 await save('usb',win,[await icon('info',82,77,76),layer(svg(action))])
 await save('battery',win,[layer(svg(rect(76.5,97.5,83,37,4,'none','#f3f5f6',3)+rect(162,105,6,21,1.8,'white')+action))])
 await save('language',win,[layer(svg(focus,240,32),0,86)])
 let power=await comp(leaf,[layer(svg(surround('dark')+rect(9.5,126.5,221,158,16,'dialog','#ffffffc7'))),await icon("sound",83,45,74,74,3,4)])
 await save('power',power)
 await save('dialogfocus',await crop(await comp(power,[layer(svg(focus,240,32),0,203)]),21,203,198,32))
 await save('eq',win,[layer(svg([...Array(5)].map((_,i)=>rect(36+40*i,119,6,98,3,'#172e31')).join('')))])
 await save('fader',svg(rect(0,0,20,12,0,'#40565c')+rect(.5,.5,19,11,2,'metal','white'),20,12))
 const cross=ref[153].slots.filter(x=>x[0].includes('快捷项 /'))
 for(let n=1;n<=4;n++)await save('quick'+n,win,[layer(svg(cross.map(([,x,y,w,h],j)=>button(x,y,w,h,n==j+1)).join('')))])
 const preview=await comp(leaf,[layer(svg(surround('leaf')+rect(14.5,152.5,211,64,13,'#102a1bc9','#ffffff4a'))),await icon('lock',101,233,38)])
 await save('glance',preview,[await art('stones',23,161,47)])
 await save('glanceplay',preview,[await icon('music',23,161,47)])
 for(let n=1;n<=2;n++){
  let cards=[]
  for(let i=0;i<2;i++){
   const bg=(await art(i?'coral':'leaf',0,0,96,128)).input
   let im=await comp(bg,[layer(svg(rect(0,0,96,8,0,'#0c1817bd')+rect(4,96,88,20,10,"glass","#ffffff75",.5),96,128)),await art('music',27,21,42),await Promise.all(['music','books','palm','sound'].map((k,j)=>art(k,9+21*j,98,15)))])
   im=await comp(im,[{...layer(svg(rect(0,0,96,128,9,'white'),96,128)),blend:'dest-in'}])
   cards.push(layer(im,20+104*i,82),layer(svg(rect(21+104*i,83,94,126,8,"none",n==1+i?"#d1ff9f":"#ffffffa6",n==1+i?2:1))))
  }
  await save('theme'+n,win,cards)
 }
 for(let n=1;n<=2;n++){
   let wall=(await art(n==1?'leaf':'coral',0,0,240,320)).input
   await save('preview'+n,wall,[layer(svg(surround("leaf")+rect(10,235,220,50,25,"glass","#ffffff75")+rect(12,236,54,48,23,"glass","#fff"))),await icon("music",68,54,104,104,5,6),await Promise.all(['music','books','palm','sound'].map((k,j)=>art(k,20+j*53,241,38)))])
 }
 let dock=['music','books','palm','sound']
 for(let i=0;i<4;i++){
   const sh=rect(9,236,222,49,24,'glass','#ffffff85')+rect(12+i*54,238,54,45,22.5,'glass','#ffffffdc')
   await save('home'+(i+1),leaf,[layer(svg(surround('leaf')+sh)),await icon(dock[i],65,56,110,110,7,6),await Promise.all(dock.map((k,j)=>art(k,20+j*54,241,38)))])
 }
 await save('library',glass,[await icon('music',22,39,49)])
 await save('menu',leaf,[layer(svg(rect(0,0,240,320,0,'#0b2116','none',0,.32)+tray+bars+rect(23,67,194,1,0,'#daedd440')))])
 await save('wps',leaf,[layer(svg(surround('dark')+card+rect(53.5,73.5,133,133,7,'#37494c','#f0ebdd99')+rect(23,263,194,6,3,'#102022cc')))])
 if(seen.size!==10)throw Error("missing vector "+seen.size)
 console.log(seen.size,fs.readdirSync(dest).length)
}
async function extra(){
 dest='build/.rockbox/Pivot/'
 let cover=await comp(svg(rect(0,0,132,132,0,'plate'),132,132),[await icon('disc',11,11,110)])
 await save('nocover',await sharp(cover).resize(116,116).png().toBuffer())
 const paperDefs='<defs><linearGradient id="page" x2="0" y2="1"><stop stop-color="#fae992"/><stop offset="1" stop-color="#fff3c1"/></linearGradient><linearGradient id="honey" x2="0" y2="1"><stop stop-color="#ffdf74"/><stop offset=".19" stop-color="#ffed9e"/><stop offset="1" stop-color="#fff8c9"/></linearGradient><linearGradient id="ice" x2="0" y2="1"><stop stop-color="#75b6c5"/><stop offset=".22" stop-color="#a7d7e3"/><stop offset="1" stop-color="#d2eafa"/></linearGradient></defs>'
 const page=svg(paperDefs+'<rect width="240" height="320" fill="url(#page)"/><path d="M19 64.5h201" stroke="#835922" opacity=".4"/>'+bars)
 await save('paper',page)
 const board=Buffer.alloc(240*320*3)
 let seed=12397
 function rand(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 for(let y=0;y<320;y++)for(let x=0;x<240;x++){
    const c=9*Math.cos(x*.3+6*Math.sin(y*.04))+29*rand()+11*rand()-20+(rand()<.04?-18:0)-y*.06
    board.set([167+c,105+c*.75,61+c*.48],(y*240+x)*3)
 }
 let cork=await sharp(board,{raw:{width:240,height:320,channels:3}}).png().toBuffer()
 for(let j=0;j<3;j++){
    let st=bars+paperDefs+rect(0,22,240,54,0,'#2e1f13','none',0,.22)+rect(0,219,240,77,0,'#2e1f13','none',0,.39)
    for(let i=0;i<(j==2?1:2);i++){
       const x=j==2?117:i==0?63:177,a=i==1?-3:3,sel=i==j||j==2
       st+='<g transform="translate('+x+' 146) rotate('+a+')">'+rect(-48,-56,100,121,3,'#2c190d','none',0,.42)+'<rect x="-50" y="-60" width="100" height="120" fill="url(#'+(i==0?'honey':'ice')+')" rx="3" stroke="'+(sel?'white':'#dbfaff80')+'" stroke-width="'+(sel?3:1)+'"/>'+rect(-46,-31,92,1,0,'#675224','none',0,.12)+circle(0,-54,4.3,i?'#207c7f':'#b45121','#743b30',.8)+circle(-1,-55,1.7,'#fff9d2')+'</g>'
    }
    await save('books'+j,cork,[layer(svg(st))])
 }
 await nativeSkins(cover)
}

function image(w,h,fn){
 const b=Buffer.alloc(3*w*h);
 for(let y=0;y<h;y++)for(let x=0;x<w;x++)b.set(fn(x,y),3*(w*y+x));
 return b;
}
const magenta=[255,0,255],sample=(img,x,y)=>img.subarray(3*(y*240+x),3*(y*240+x)+3);
function coverage(x,y,w,h,r){
 const dx=Math.max(0,r-x-.5,x+.5-w+r),dy=Math.max(0,r-y-.5,y+.5-h+r);
 return Math.min(1,Math.max(0,r+.5-Math.hypot(dx,dy)));
}
const mix=(a,b,t)=>a.map((v,i)=>Math.round(v*(1-t)+b[i]*t));
function rounded(w,h,r,fn,bg) {
 return image(w,h,(x,y)=>{const a=coverage(x,y,w,h,r);return a===0?magenta:mix(bg(x,y),fn(x,y),a)});
}
async function nativeSkins(cover){
 const w='build/.rockbox/wps/'
 for(const name of ['PivotLeaf','PivotCoral','PivotGlass']){
 const out=w+name+'/'
 fs.mkdirSync(out,{recursive:true})
 const mp=dest+'v2/'
 const file=name=='PivotGlass'?'menu':'wps'
 for(let [n,src] of [['leaf',mp],['coral',mp+'c/'],[file+'-bg',mp+(name=='PivotCoral'?'c/':'')]])fs.copyFileSync(src+file+'.bmp',out+n+'.bmp')
 const bitmap=(k,width,height,raw)=>fs.writeFileSync(out+k+'.bmp',bmp(width,height,raw))
 function unpack(file){
  let b=fs.readFileSync(file)
  return image(240,320,(x,y)=>{const i=54+((319-y)*240+x)*3;return [b[i+2],b[i+1],b[i]]})
 }
 const sbs=unpack(mp+'menu.bmp'),wps=unpack(mp+'wps.bmp')
 bitmap('battery',22,130,image(22,130,(x,y)=>{
   const s=Math.floor(y/10),v=y%10
   if(x>=20 && v>=3&&v<=6)return [224,239,226]
   if(x<20&&(x==0||v==0||x==19||v==9))return [235,245,235]
   if(s==12&&Math.abs(x-9)<2+((v==4||v==5)?2:0))return [250,220,126]
   if(x>=2&&v>=2&&v<=7&&x<2+Math.floor(16*s/11)&&x<18)return s<2?[244,128,62]:[184,222,149]
   return magenta
 }))
 if(name=='PivotGlass'){
 for(let selected of [false,true]) {
  let expand=c=>c.map((v,i)=>(v&[248,252,248][i])|(v>>[5,6,5][i]));
  let a=expand(selected?[229,234,207]:[54,81,62]),b=expand(selected?[167,196,158]:[43,67,53]);
  bitmap(selected?'menu-focus':'menu-row',202,33,rounded(202,33,8,
   (x,y)=>mix(a,b,Math.max(0,Math.min(26,y-3))*Math.floor(65536/27)/65536),(x,y)=>sample(sbs,19+x,75+y)));
 }

 continue
 }
 bitmap('no-cover',132,132,await sharp(cover).removeAlpha().raw().toBuffer())
 const side=132,r=7,slices=[];
 for(let y=0;y<side;y++){
  let width=0;while(width<r&&coverage(width,y,side,side,r)<1)++width;
  if(width===0)continue;
  for(let x of [0,side-width])slices.push({x,y,width});
 }
 const atlas=image(r,slices.length,(i,j)=>{
   let {x,y,width}=slices[j];x+=i;
   return i>=width?magenta:mix(sample(wps,x+54,y+74),y<66?[173,188,179]:[112,133,126],coverage(x,y,side,side,r));
 });
 bitmap('cover-corners',r,slices.length,atlas);
 const rail=(x,y)=>sample(wps,x+23,y+263);
 const g=[[239,255,220],[220,245,188],[189,226,150],[167,206,126],[131,179,85],[85,127,54]];
 bitmap('progress-track',194,6,image(194,6,rail));
 bitmap('progress',194,6,image(194,6,(x,y)=>mix(rail(x,y),g[y],coverage(x,y,200,6,3))));
 bitmap('progress-end',3,6,image(3,6,(x,y)=>mix(rail(90,y),g[y],coverage(3+x,y,6,6,3))));
 bitmap('transport',12,24,image(12,24,(x,y)=>{
   let v=y%12,active=(y<12?(x<4||x>=8)&&x>=1&&x<=10:(x>=2&&Math.abs(v-5.5)<=(11-x)*.62));
   return active?[193,241,144]:magenta;
 }));

 }
}
run(false).then(()=>{dest+='c/';fs.mkdirSync(dest,{recursive:true});return run(true)}).then(extra).catch(e=>{console.error(e);process.exit(1)})
