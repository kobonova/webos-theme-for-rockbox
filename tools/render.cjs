// SPDX-License-Identifier: LicenseRef-MITNC-1.0
// Copyright 2026 kobonova
// Pivot for FiiO M3K, 240 × 320. Run from the checkout with node tools/render.cjs.
// All backgrounds are 24-bit BMP. Rockbox draws text, progress and album covers at runtime.
'use strict'
const fs = require('node:fs')
const sharp = require('sharp')
const layout = require('./layout.json')
const root = 'build/.rockbox/Pivot/'
let dest = root + 'v2/'
fs.mkdirSync(dest, { recursive: true })

function bmp(w, h, raw) {
  let stride = (3 * w + 3) & ~3,
    n = 54 + stride * h,
    b = Buffer.alloc(n)
  b.write('BM')
  for (const [p, k] of [
    [2, n],
    [10, 54],
    [14, 40],
    [18, w],
    [22, h],
    [28, 24],
    [34, stride * h],
  ])
    b.writeUInt32LE(k, p)
  b.writeUInt16LE(1, 26)
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      let j = 54 + (h - 1 - y) * stride + 3 * x,
        k = (y * w + x) * 3
      b[j] = raw[k + 2]
      b[j + 1] = raw[k + 1]
      b[j + 2] = raw[k]
    }
  return b
}
// Stops use exact pixel offsets for the highlight and the darkening behind
// the status and footer. The glass is a tinted layer over an unblurred wallpaper.
const def = {
  plate: [
    [0, '#52696f'],
    [0.13, '#586f74'],
    [0.53, '#445c62'],
    [1, '#2a4147'],
  ],
  edge: [
    [0, '#ffffff86'],
    [0.2, '#ffffff41'],
    [0.52, '#ffffff2b'],
    [0.75, '#ffffff26'],
    [1, '#ffffff46'],
  ],
  outerLeaf: [
    [0, '#04170816'],
    [0.49, '#00181014'],
    [1, '#02150d4b'],
  ],
  outerCoral: [
    [0, '#04170840'],
    [0.49, '#00181016'],
    [1, '#02150d73'],
  ],
  dark: ['#0417085e', '#00181013', '#02150da0'],
  green: ['#04170836', '#0018100b', '#02150d75'],
  mainLeaf: [
    [0, '#081811c6'],
    [0.24, '#05121168'],
    [0.4, '#04111156'],
    [0.7, '#04161280'],
    [1, '#03130fd9'],
  ],
  mainCoral: [
    [0, '#081811bf'],
    [0.24, '#05121164'],
    [0.4, '#04111158'],
    [0.7, '#04161283'],
    [1, '#03130fd9'],
  ],
  tray: [
    [0, '#0d261be0'],
    [0.24, '#0d271bb0'],
    [0.45, '#0b271abf'],
    [0.72, '#082318ce'],
    [1, '#041b12e5'],
  ],
  f: ['#e6f1d9', '#c2d9b7', '#a0c39e'],
  glass: [
    [0, '#ffffff54'],
    [0.44, '#fcffff21'],
    [0.5, '#d7eee418'],
    [0.93, '#526c5c2b'],
    [1, '#273c2c59'],
  ],
  track: ['#122529', '#263d40'],
  fill: ['#e5ffd8', '#96c477'],
  off: ['#465555', '#819190'],
  on: ['#528845', '#a2c578'],
  dialog: ['#f2f6f1', '#b8c6c6'],
  metal: ['#ffffff', '#c4d1cf'],
}
const defs = Object.entries(def)
  .map(
    ([id, c]) =>
      '<linearGradient id="' +
      id +
      '" x2="0" y2="1">' +
      c
        .map((v, i) => {
          const [pos, col] = Array.isArray(v) ? v : [i / (c.length - 1), v]
          return (
            '<stop offset="' +
            pos +
            '" stop-color="' +
            col.slice(0, 7) +
            '" stop-opacity="' +
            (col.length == 9 ? parseInt(col.slice(7), 16) / 255 : 1) +
            '"/>'
          )
        })
        .join('') +
      '</linearGradient>',
  )
  .join('')
function rect(x, y, w, h, r, fill, stroke = 'none', sw = 1, opacity = 1) {
  return (
    '<rect x="' +
    x +
    '" y="' +
    y +
    '" width="' +
    w +
    '" height="' +
    h +
    '" rx="' +
    r +
    '" fill="' +
    (def[fill] ? 'url(#' + fill + ')' : fill) +
    '" stroke="' +
    stroke +
    '" stroke-width="' +
    sw +
    '" opacity="' +
    opacity +
    '"/>'
  )
}
const svg = (s, w = 240, h = 320) =>
  Buffer.from(
    '<svg xmlns="http://www.w3.org/2000/svg" width="' +
      w +
      '" height="' +
      h +
      '"><defs>' +
      defs +
      '</defs>' +
      s +
      '</svg>',
  )
const layer = (input, left = 0, top = 0) => ({ input, left: Math.round(left), top: Math.round(top) })
const circle = (cx, cy, r, c, stroke = 'none', sw = 1) =>
  '<circle cx="' +
  cx +
  '" cy="' +
  cy +
  '" r="' +
  r +
  '" fill="' +
  c +
  '" stroke="' +
  stroke +
  '" stroke-width="' +
  sw +
  '"/>'
const controls = {
  dial: svg(
    circle(86, 86, 81, '#0d191a80') +
      circle(86, 83, 79.5, 'url(#track)', '#a2b4b9', 1.6) +
      circle(86, 83, 77, 'none', '#0a13186f', 2),
    172,
    172,
  ),
  led: svg(circle(2, 2, 2, '#c3fa7a'), 4, 4),
  tick: svg(circle(2, 2, 2, '#dce8e7'), 4, 4),
  tinyLed: svg(rect(0, 0, 2, 2, 0, '#c3fa7a'), 2, 2),
  tiny: svg(rect(0, 0, 2, 2, 0, '#dce8e7'), 2, 2),
  sun: svg(
    '<defs><radialGradient id="orb" cx=".43" cy=".3" r=".7"><stop stop-color="#fffbe6"/><stop offset="1" stop-color="#ffc35d"/></radialGradient></defs>' +
      circle(44, 44, 27.5, 'url(#orb)', '#ffebc1'),
    88,
    88,
  ),
  sunbeam: svg(circle(3, 3, 2.8, '#ffe3a9'), 6, 6),
  knob: svg(circle(10, 11, 9.5, '#10262970') + circle(10, 9, 8.8, 'url(#metal)', '#d8e3de'), 20, 20),
  toggle: svg(circle(11, 11, 10.5, 'url(#metal)', '#839394'), 22, 22),
}
const art = async (k, x, y, w, h = w) => {
  if (k === 'leaf' || k === 'coral') {
    const scene = await sharp(__dirname + '/../assets/wallpapers/' + k + '.png')
      .resize(w, h, { fit: 'cover' })
      .png()
      .toBuffer()
    return layer(scene, x, y)
  }
  if (Object.hasOwn(controls, k)) return layer(controls[k], x, y)
  const f = __dirname + '/../assets/icons/' + k + '.svg'
  return layer(
    await sharp(f, { density: 165 })
      .resize(w, h, { fit: 'contain', background: '#00000000' })
      .png()
      .toBuffer(),
    x,
    y,
  )
}

async function icon(k, x, y, w, h = w, d = 2, blur = 1.6, opacity = 0.34) {
  const im = await art(k, x, y, w, h)
  if (!blur) return [im]
  const pad = Math.ceil(blur * 2)
  const sh = await sharp(im.input)
    .ensureAlpha()
    .extend({ top: pad, bottom: pad, right: pad, left: pad, background: '#00000000' })
    .linear([0, 0, 0, opacity], [0, 0, 0, 0])
    .blur(blur)
    .png()
    .toBuffer()
  return [layer(sh, x - pad, y - pad + d), im]
}
const comp = (b, l) => sharp(b).composite(l.flat()).png().toBuffer()
const crop = (b, left, top, width, height) =>
  sharp(b).extract({ left, top, width, height }).png().toBuffer()
// A shared coverage mask is applied after RGB565 dithering. No residual
// light from noise or wallpaper in the black corners.
let mask
const save = async (n, b, l = []) => {
  const a = l.length ? await comp(b, l) : b
  const { data, info } = await sharp(a)
    .flatten({ background: '#000000' })
    .removeAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true })
  const screen = info.width === 240 && info.height === 320
  if (screen || n === 'lit') {
    let seed = 58237
    for (let y = 0; y < info.height; y++)
      for (let x = 0; x < info.width; x++) {
        const p = y * info.width + x
        // Stable luminance noise, without periodic bands from signed modulo.
        seed ^= seed << 13
        seed ^= seed >>> 17
        seed ^= seed << 5
        const jitter = (seed >>> 0) / 2147483648 - 1
        const alpha = screen ? mask[p] / 255 : 1
        for (let c = 0; c < 3; c++) {
          const k = p * 3 + c
          data[k] = Math.round(
            Math.min(255, Math.max(0, data[k] + (c === 1 ? 1.6 : 3.2) * jitter)) * alpha,
          )
        }
      }
  }
  fs.writeFileSync(dest + n + '.bmp', bmp(info.width, info.height, data))
  return a
}
// The 1 px inside stroke uses a half-integer centre line. Both the R34
// outer screen and inner R27 radius at (7,7) share centre (34,34).
const lines = [33, 284].map((y) => rect(24, y, 192, 1, 0, '#ffffff2e')).join('')
const panel = (rim, fill) =>
  rect(0, 0, 240, 320, 0, rim) + rect(7.5, 7.5, 225, 305, 26.5, fill, 'url(#edge)') + lines
const card = panel('dark', 'plate')
const tray = panel('green', 'tray')
const main = (coral) => panel(coral ? 'outerCoral' : 'outerLeaf', coral ? 'mainCoral' : 'mainLeaf')
const focus = rect(21.5, 0.5, 197, 31, 8.5, 'f', '#f5ffeb99')
const action = rect(36.5, 234.5, 167, 36, 8, 'f', '#f5ffeb99')
const button = (x, y, w, h, sel) =>
  rect(x + 0.5, y + 0.5, w - 1, h - 1, 9, sel ? 'f' : 'glass', '#ffffff80')
async function run(isCoral) {
  if (!mask)
    mask = await sharp(svg(rect(0, 0, 240, 320, 34, 'white')))
      .extractChannel('alpha')
      .raw()
      .toBuffer()
  const leaf = (await art(isCoral ? 'coral' : 'leaf', 0, 0, 240, 320)).input
  const win = await save('win', leaf, [layer(svg(card))])
  const glass = await save('menu', leaf, [layer(svg(tray))])
  const shadow = await sharp(svg(rect(53, 76, 134, 134, 7, '#00000070')))
    .blur(2.9)
    .png()
    .toBuffer()
  // Album art, progress bar and controls are rendered live by the WPS.
  await save('wps', win, [
    layer(shadow),
    layer(svg(rect(53.5, 73.5, 133, 133, 7, '#37494c', '#f0ebdd99'))),
  ])
  const dock = ['music', 'books', 'palm', 'sound']
  async function home(coral, index = 0) {
    const wall = (await art(coral ? 'coral' : 'leaf', 0, 0, 240, 320)).input
    const shelf = rect(16.5, 230.5, 207, 46, 23, 'glass', '#ffffff75')
    const selection = rect(19.5 + 49 * index, 233.5, 53, 40, 20, 'glass', '#ffffffe0')
    const hero = await icon(dock[index], 68, 58, 103, 103, 8, 5.2, 0.72)
    const row = await Promise.all(dock.map((k, j) => icon(k, 29 + 49 * j, 236, 35, 35, 3, 2.5, 0.56)))
    return comp(wall, [layer(svg(main(coral) + shelf)), hero, row.flat(), layer(svg(selection))])
  }
  const previews = [await home(false), await home(true)]
  for (let i = 0; i < 2; i++) await save('preview' + (i + 1), previews[i])
  await save('home1', previews[Number(isCoral)])
  for (let i = 1; i < 4; i++) await save('home' + (i + 1), await home(isCoral, i))
  await save('library', glass, [await icon('music', 23, 42, 47)])
  for (const [n, header, icons] of [
    ['tools', 'palm', ['photos', 'palm', 'clock', 'watch']],
    ['files', null, ['music', 'books', 'disc', 'photos']],
    ['plugins', null, ['clock', 'watch', 'books', 'palm']],
    ['prefs', 'sound'],
    ['sound', 'sound'],
    ['display', 'lock'],
  ]) {
    const bg = header ? glass : win
    let layers = header ? [await icon(header, 23, 42, 47, 47, 2, 2)] : []
    if (icons)
      for (let i = 0; i < icons.length; i++) {
        let y = layout.menuRows[n][i]
        let a = await icon(icons[i], 29, y + 2, 28, 28, 1, 1)
        layers.push(a)
        let hi = await comp(bg, [layer(svg(focus, 240, 32), 0, y), a])
        await save(n + (i + 1), await crop(hi, 21, y, 198, 32))
      }
    await save(n, bg, layers)
  }
  await save(
    'selector',
    await crop(await comp(win, [layer(svg(focus, 240, 32), 0, 100)]), 21, 100, 198, 32),
  )
  await save(
    'glassfocus',
    await crop(await comp(glass, [layer(svg(focus, 240, 32), 0, 100)]), 21, 100, 198, 32),
  )
  const field = await sharp(leaf).blur(3.4).png().toBuffer()
  await save('time', field, [
    layer(svg(main(isCoral) + rect(36.5, 231.5, 167, 38, 18, 'glass', '#ffffffab'))),
  ])
  const dial = await art('dial', 34, 72)
  // The Lua stopwatch samples lit.bmp at these same rounded screen coordinates.
  const ticks = async (on) =>
    await Promise.all(
      layout.ticks.map(([x, y, w]) =>
        art(w === 4 ? (on ? 'led' : 'tick') : on ? 'tinyLed' : 'tiny', x, y),
      ),
    )
  await save('watch', win, [dial, await ticks(false)])
  await save('lit', await crop(await comp(win, [dial, await ticks(true)]), 48, 82, 144, 146))
  let sl = await comp(win, [layer(svg(rect(22.5, 217.5, 195, 7, 3.5, 'track', '#0000007a', 0.5)))])
  await save('volume', sl, [await icon('sound', 79, 77, 82, 82, 4, 4)])
  await save('brightness', sl, [
    await art('sun', 76, 73),
    await Promise.all(layout.rays.map(([x, y]) => art('sunbeam', x, y))),
  ])
  const fg = await comp(sl, [layer(svg(rect(23, 218, 194, 6, 3, 'fill')))])
  await save('bar', await crop(fg, 23, 218, 194, 6))
  await save(
    'knob',
    await crop(
      await comp(sl, [layer(svg(rect(23, 218, 105, 6, 0, 'fill'))), await art('knob', 118, 212)]),
      118,
      212,
      20,
      20,
    ),
  )
  await save('sleep', win, [await icon('clock', 80, 84, 80)])
  for (const n of ['on', 'off']) {
    const toggle = await comp(win, [
      layer(svg(rect(163.5, 41.5, 50, 23, 12, n, '#13202280'))),
      await art('toggle', n === 'on' ? 191 : 163, 42),
    ])
    await save(n, await crop(toggle, 162, 40, 54, 28))
  }
  await save('about', win, [await icon('info', 88, 73, 64)])
  await save('usb', win, [await icon('info', 82, 77, 76), layer(svg(action))])
  await save('battery', win, [
    layer(
      svg(
        rect(76.5, 97.5, 83, 37, 4, 'none', '#f3f5f6', 3) + rect(162, 105, 6, 21, 1.8, 'white') + action,
      ),
    ),
  ])
  await save('language', win, [layer(svg(focus, 240, 32), 0, 86)])
  let power = await comp(leaf, [
    layer(svg(tray + rect(14.5, 126.5, 211, 152, 16, 'dialog', '#ffffffc7'))),
    await icon('sound', 83, 45, 74, 74, 3, 4),
  ])
  await save('power', power)
  await save(
    'dialogfocus',
    await crop(await comp(power, [layer(svg(focus, 240, 32), 0, 203)]), 21, 203, 198, 32),
  )
  await save('eq', win, [
    layer(svg([...Array(5)].map((_, i) => rect(36 + 40 * i, 119, 6, 98, 3, '#172e31')).join(''))),
  ])
  await save(
    'fader',
    svg(rect(0, 0, 20, 12, 0, '#40565c') + rect(0.5, 0.5, 19, 11, 2, 'metal', 'white'), 20, 12),
  )
  for (let n = 1; n <= 4; n++) {
    const buttons = layout.quickButtons
      .map(([x, y, w, h], j) => button(x, y, w, h, n === j + 1))
      .join('')
    await save('quick' + n, win, [layer(svg(buttons))])
  }
  const preview = await comp(leaf, [
    layer(svg(main(isCoral) + rect(14.5, 152.5, 211, 64, 13, '#102a1bc9', '#ffffff4a'))),
    await icon('lock', 101, 223, 38),
  ])
  await save('glance', preview, [await art('disc', 23, 161, 47)])
  await save('glanceplay', preview, [await icon('music', 23, 161, 47)])
  for (let n = 1; n <= 2; n++) {
    let cards = []
    for (let i = 0; i < 2; i++) {
      const thumb = await sharp(previews[i]).resize(96, 128).png().toBuffer()
      const clip = svg(rect(0, 0, 96, 128, 13.6, 'white'), 96, 128)
      const im = await comp(thumb, [{ ...layer(clip), blend: 'dest-in' }])
      cards.push(
        layer(im, 20 + 104 * i, 82),
        layer(
          svg(
            rect(
              21 + 104 * i,
              83,
              94,
              126,
              12.6,
              'none',
              n == 1 + i ? '#d1ff9f' : '#ffffffa6',
              n == 1 + i ? 2 : 1,
            ),
          ),
        ),
      )
    }
    await save('theme' + n, win, cards)
  }
}

// Shared reading surfaces. Lua draws titles and excerpts at x 66, 174, or
// 120 for the final unpaired book. The 90 × 110 sheets pivot around y 148.
async function books() {
  const paperDefs =
    '<defs><linearGradient id="page" x2="0" y2="1"><stop stop-color="#fae992"/><stop offset="1" stop-color="#fff3c1"/></linearGradient><linearGradient id="honey" x2="0" y2="1"><stop stop-color="#ffdf74"/><stop offset=".19" stop-color="#ffed9e"/><stop offset="1" stop-color="#fff8c9"/></linearGradient><linearGradient id="ice" x2="0" y2="1"><stop stop-color="#75b6c5"/><stop offset=".22" stop-color="#a7d7e3"/><stop offset="1" stop-color="#d2eafa"/></linearGradient></defs>'
  const board = Buffer.alloc(240 * 320 * 3)
  let seed = 12397
  function rand() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
  for (let y = 0; y < 320; y++)
    for (let x = 0; x < 240; x++) {
      const c =
        9 * Math.cos(x * 0.3 + 6 * Math.sin(y * 0.04)) +
        29 * rand() +
        11 * rand() -
        20 +
        (rand() < 0.04 ? -18 : 0) -
        y * 0.06
      board.set([167 + c, 105 + c * 0.75, 61 + c * 0.48], (y * 240 + x) * 3)
    }
  let cork = await sharp(board, { raw: { width: 240, height: 320, channels: 3 } })
    .png()
    .toBuffer()

  const shadow = await sharp(svg(rect(7, 11, 226, 306, 27, '#1708009a')))
    .blur(4)
    .png()
    .toBuffer()
  const base = await comp(cork, [layer(shadow)])
  const frame = (fill) => rect(7.5, 7.5, 225, 305, 26.5, fill, 'url(#edge)')
  const brownRules =
    [33, 284].map((y) => rect(24, y, 192, 1, 0, '#5839002f')).join('') +
    rect(22, 70, 196, 1, 0, '#5839003d')
  await save('paper', base, [layer(svg(paperDefs + frame('url(#page)') + brownRules))])
  // Reuse the cork noise on the inner card. Shade only the label areas.
  const shade =
    '<defs><linearGradient id="shade" x2="0" y2="1"><stop stop-color="#110801" stop-opacity=".68"/><stop offset=".44" stop-color="#160801" stop-opacity=".36"/><stop offset=".69" stop-color="#160801" stop-opacity=".58"/><stop offset="1" stop-color="#160801" stop-opacity=".79"/></linearGradient></defs>'
  const shelf = await comp(cork, [layer(svg(shade + frame('url(#shade)') + lines))])
  for (let j = 0; j < 3; j++) {
    let shadows = '',
      sheets = ''
    for (let i = 0; i < (j === 2 ? 1 : 2); i++) {
      const x = j === 2 ? 120 : i === 0 ? 66 : 174,
        a = i === 1 ? -3 : 3,
        sel = i === j || j === 2
      const group = (y, body) =>
        '<g transform="translate(' + x + ' ' + y + ') rotate(' + a + ')">' + body + '</g>'
      shadows += group(153, rect(-45, -55, 90, 110, 3, '#17080088'))
      const fill = i === 0 ? 'url(#honey)' : 'url(#ice)'
      const note = rect(-45, -55, 90, 110, 3, fill, sel ? '#fffef3' : '#ebf9f45e', sel ? 2 : 0.65)
      const pin =
        circle(0, -48, 3.8, i ? '#207c7f' : '#b45121', '#743b30', 0.65) +
        circle(-1, -49, 1.45, '#fff9d2')
      sheets += group(148, note + rect(-40, -19, 80, 1, 0, '#67522422') + pin)
    }
    const cast = await sharp(svg(shadows)).blur(2.6).png().toBuffer()
    await save('books' + j, shelf, [layer(cast), layer(svg(paperDefs + sheets))])
  }
}

async function build() {
  await run(false)
  await books()
  dest = root + 'v2/c/'
  fs.mkdirSync(dest, { recursive: true })
  await run(true)
  dest = root
  const cover = await comp(svg(rect(0, 0, 132, 132, 0, 'plate'), 132, 132), [
    await icon('disc', 11, 11, 110),
  ])
  await save('nocover', await sharp(cover).resize(116, 116).png().toBuffer())
  await nativeSkins(cover)
  fs.copyFileSync(root + 'v2/glassfocus.bmp', root + 'focus.bmp')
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
 const mp=root+'v2/'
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
   (x,y)=>mix(a,b,Math.max(0,Math.min(26,y-3))*Math.floor(65536/27)/65536),(x,y)=>sample(sbs,19+x,70+y)));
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
 bitmap('transport',12,24,image(12,24,(x,y)=>{
   let v=y%12,active=(y<12?(x<4||x>=8)&&x>=1&&x<=10:(x>=2&&Math.abs(v-5.5)<=(11-x)*.62));
   return active?[193,241,144]:magenta;
 }));

 }
}

build().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
