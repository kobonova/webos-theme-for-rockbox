-- SPDX-License-Identifier: GPL-2.0-or-later
-- Copyright 2026 kobonova
-- Pivot for FiiO M3K | native Rockbox Lua | 240 x 320
-- Actual music, clocks, reading and key handling. Never writes any firmware.
require("rb_defines")
require("buttons")
local B,DIR = rb.buttons,"/.rockbox/Pivot/"
local UI={clock=require("strftime")}
-- Rockbox has no timezone on the player. The SDL host, however, may use
-- local mktime and UTC gmtime. Round-trip wall time to find the offset
-- without hardcoding a timezone. strftime.lua uses zero-based month/wday.
function UI.date(fmt)
    local now=os.time()
    if not now then return os.date(fmt) end
    if not UI.timeOffset or not UI.refresh or now>=UI.refresh then
        local t=UI.clock.gmtime(now)
        local localTime=os.time({year=t.year+1900,month=t.month+1,day=t.day,
                                 hour=t.hour,min=t.min,sec=t.sec})
        local delta=localTime and now-localTime or 0
        UI.timeOffset=math.abs(delta)<=14*3600 and delta or 0
        UI.refresh=now+300
    end
    return UI.clock.os_date(fmt,now+UI.timeOffset)
end
function UI.setting(key,default)
    local ok,value=pcall(function()
        require("settings")
        require("rbsettings")
        return rb.settings.read("global_settings",rb.system.global_settings[key],"system")
    end)
    if ok and value~=nil then return value end
    return default
end
-- Resolve interface labels only. Never translate filenames, book text or tags.
UI.zh=tostring(UI.setting("lang_file","")):lower():find("chinese",1,true)~=nil
function UI.L(c,e) if UI.zh then return c else return e end end
local function font(s)
    local id = rb.font_load("/.rockbox/fonts/"..s..".fnt")
    return id >= 0 and id or rb.FONT_UI
end
UI.num=font("26-Pivot-Digits")
local big=font("46-Pivot-Sans")
local small,body,bold,title = font("12-Pivot-Sans"),font("14-Pivot-Menu"),font("15-Pivot-Bold"),font("19-Pivot-Sans")
local function cleanup()
    rb.lcd_setfont(rb.FONT_UI)
    rb.lcd_set_drawmode(3)
    for _,v in ipairs({small,body,bold,title,big,UI.num}) do if v~=rb.FONT_UI then rb.font_unload(v) end end
end
local rgb=rb.lcd_rgbpack
local white,mist,ink,leaf,dim,brown=rgb(255,255,255),rgb(211,225,216),rgb(30,51,50),rgb(190,227,148),rgb(89,114,101),rgb(77,57,14)
local function box(x,y,w,h,c)
    if w<=0 or h<=0 then return end
    rb.lcd_set_foreground(c)
    rb.lcd_fillrect(x,y,w,h)
end
local function glyph(s,i)
    local c=s:byte(i)
    return (not c or c<128) and 1 or (c<224 and 2 or (c<240 and 3 or 4))
end
local function abbr(s,lim,f)
    local _,w,h=rb.font_getstringsize(s,f)
    if w<=lim then return s,w,h end
    local k,last=1,""
    while k<=#s do
        k=k+glyph(s,k)
        local t=s:sub(1,k-1).."…"
        if rb.font_getstringsize(t,f)>lim then break end
        last=t
    end
    return last,rb.font_getstringsize(last,f),h
end
local function label(s,x,y,lim,f,col,align)
    f=f or body
    local t,w,h=abbr(tostring(s or ""),lim,f)
    if align=='m' then x=x-w/2 elseif align=='r' then x=x-w end
    rb.lcd_setfont(f)
    rb.lcd_set_drawmode(2)
    rb.lcd_set_foreground(col or white)
    rb.lcd_putsxy(x,y-h/2,t)
end
local function middle(s,y,lim,f,c) label(s,120,y,lim,f,c,"m") end
local function read(name) return rb.read_bmp_file(DIR..name..".bmp",false,false) end
local function paint(img,x,y,w,h)
    if img then rb.lcd_bitmap(img,x,y,w,h) end
end
local missing=read("nocover")
local backdrop,last_bg
local function bg(key)
    if last_bg~=key then
        backdrop=nil
        collectgarbage("collect")
        backdrop=read(key)
        last_bg=key
    end
    if backdrop then paint(backdrop,0,0,240,320) else box(0,0,240,320,ink) end
end
-- R34 / R27. Keep all status and action text inside the black bezel.
local books,book,pg
local state,pos,stack="home",1,{}
local function bar()
    local paper=state=="reader" or state=="bookmark" or state=="saved"
    local pen=paper and brown or white
    local power=rb.battery_level()
    label("Pivot",24,21,60,small,pen)
    middle(UI.date("%H:%M"),21,62,small,pen)
    label(power<0 and "--" or power.."%",191,21,39,small,pen,"r")
    rb.lcd_set_foreground(pen)
    rb.lcd_drawrect(196,17,18,9)
    box(214,19,2,5,pen)
    if power>0 then
        local width=math.min(14,math.max(1,(14*power+50)/100))
        box(198,19,width,5,power<15 and rgb(229,102,51) or (paper and rgb(129,102,33) or leaf))
    end
end
local volumeText,volumeExpiry
if UI.zh then UI.verb={["确认打开"]="确认",["播放界面"]="播放页",["返回上级"]="返回",["确认播放"]="播放",["确认阅读"]="阅读",["确认书签"]="书签",["返回书架"]="回书架",["返回曲库"]="回曲库",["确认曲目"]="看曲目",["确认完成"]="完成",["确认开启"]="开启",["确认关闭"]="关闭",["确认开始"]="开始",["确认继续"]="继续",["确认暂停"]="暂停",["确认预览"]="预览",["确认应用"]="应用",["取消返回"]="取消",["确认秒表"]="秒表",["确认返回"]="返回",["确认取消"]="取消",["确认关机"]="关机",["确认试听"]="试听",["返回设置"]="回设置",["返回声音"]="回声音",["确认保存"]="保存",["返回主屏"]="回首页"} else UI.verb={} end
local function hint(l,c,r)
    local paper=state=="reader" or state=="bookmark" or state=="saved"
    local pen=paper and brown or rgb(238,244,231)
    if volumeText and state~="volume" then middle(volumeText,298,180,small,pen) return end
    local t={}
    for _,s in ipairs({l,c,r}) do
        if s and s~="" then t[#t+1]=UI.verb[s] or s end
    end
    if #t==0 then return end
    local slot=198/#t
    for i,s in ipairs(t) do
        local start=21+(i-1)*slot
        if i>1 then box(start,294,1,9,paper and rgb(191,164,88) or rgb(108,132,120)) end
        local center=start+slot/2
        local w=rb.font_getstringsize(s,small)
        local j,x=1,center-(w+#s/3-1)/2
        if not UI.zh or w+#s/3>slot-6 then label(s,center,298,slot-5,small,pen,"m")
        else
            while j<=#s do
                local after=j+glyph(s,j)
                local ch=s:sub(j,after-1)
                label(ch,x,298,25,small,pen)
                x=x+rb.font_getstringsize(ch,small)+1
                j=after
            end
        end
    end
end

local function enter(k,p)
    if UI.before then UI.before(k) end
    stack[#stack+1]={state,pos}
    state,pos=k,p or 1
end
local function pop()
    if UI.depart then UI.depart() end
    local prev=table.remove(stack)
    if prev then state,pos=prev[1],prev[2] else state,pos="home",1 end
end
local function root()
    if UI.clear then UI.clear() end
    local dock=state=="home" and pos or (stack[1] and stack[1][1]=="home" and stack[1][2] or 1)
    state,pos,stack="home",dock,{}
end
local function now()
    return rb.audio("status")
end
local function header(s,idx,n)
    label(s,24,53,120,title)
    if idx and n then label(idx.." / "..n,214,53,74,small,mist,"r") end
end
local function rows(items,top,step,count)
    local start=math.max(1,math.min(pos-2,#items-count+1))
    for i=start,math.min(start+count-1,#items) do
        local v=items[i]
        local y=top+(i-start)*step
        local sel=i==pos
        if sel then paint(UI.fn.icon(state=="library" and "glassfocus" or "selector"),21,y-16,198,32)
        elseif i<math.min(start+count-1,#items) and i+1~=pos then box(30,y+step/2,180,1,dim) end
        local right=v[2] or ""
        local gap=(right~="" and math.min(66,rb.font_getstringsize(right,small)+9) or 0)
        label(v[1],31,y,162-gap,body,sel and ink or white)
        if right~="" then label(right,193,y,gap,small,sel and ink or mist,"r") end
        if not sel then label("›",205,y,12,body,mist,"m") end
    end
end
local exit
local function leave(code)
    exit=code
end
local function native() leave(rb.PLUGIN_GOTO_ROOT) end
local function wps()
    if now()==0 and rb.playlist("amount")==0 then
        UI.fn.explain(UI.L("正在播放","Now Playing"),UI.L("暂无播放","Nothing playing"),UI.L("从音乐进入文件浏览","Open Music, then Files"),UI.L("选择一首歌开始播放","Choose a track to play"))
    else leave(rb.PLUGIN_GOTO_WPS) end
end
local function wrap(i,n) return n>0 and (((i-1)%n+n)%n)+1 or 1 end
local function tip(s) rb.splash(85,s) end
local function volume(d)
    rb.adjust_volume(d)
    local v=rb.sound("current",0)
    volumeText=string.format(UI.L("音量  %s%d.%d dB","Volume  %s%d.%d dB"),v<0 and "-" or "",math.abs(v)/10,math.abs(v)%10)
    volumeExpiry=rb.current_tick()+100
end

local lists=DIR.."lists/"
local albums,artists,tracks,setname,heading
-- Optional user-generated indexes never block browsing a new card.
local function catalog(key)
    local result={}
    local f=rb.file_exists(lists..key..".tsv") and io.open(lists..key..".tsv","r")
    if f then
        for line in f:lines() do
            local t,a,n,k=line:match("^(.-)\t(.-)\t(%d+)\t(%d+)")
            if t then result[#result+1]={t,n..UI.L(" 首",n=="1" and " track" or " tracks"),a,k} end
        end
        f:close()
    end
    return result
end
function UI.index()
    if albums then return end
    albums,artists=catalog("a"),catalog("r")
    UI.total=0
    local f=rb.file_exists(lists.."all.txt") and io.open(lists.."all.txt","r")
    if f then
        for line in f:lines() do UI.total=UI.total+1 end
        f:close()
    end
    UI.library={}
    local function add(caption,value,route)
        UI.library[#UI.library+1]={caption,value or "",route}
    end
    if #albums>0 then add(UI.L("专辑","Albums"),tostring(#albums),"albums") end
    if #artists>0 then add(UI.L("艺术家","Artists"),tostring(#artists),"artists") end
    if UI.total>0 then add(UI.L("全部曲目","All tracks"),tostring(UI.total),"all") end
    add(UI.L("文件浏览","Files"),nil,"musicdir")
    if #UI.library==1 then
        if rb.dir_exists("/MUSIC") then add(UI.L("存储卡根目录","SD card"),nil,"rootdir") end
        add(UI.L("如何导入音乐","Add music"),nil,"import")
    end
    add(UI.L("正在播放","Now Playing"),nil,"playing")
    if #UI.library<5 then add(UI.L("回到主屏","Home"),nil,"home") end
end
local function library()
    UI.index()
    enter('library')
end
local function tracklist(name,t)
    local f=io.open(lists..name..".txt","r")
    if not f then tip(UI.L("曲目索引缺失，请用文件浏览","No index. Open Files.")) return end
    tracks={}
    setname,heading=name,t
    for v in f:lines() do
        local index=#tracks+1
        local prefix=v:match("^(%d%d?%d?)%s+")
        tracks[index]={prefix and tonumber(prefix)==index and v or string.format("%02d  %s",index,v)}
    end
    f:close()
    if #tracks>0 then enter("tracks") else tip(UI.L("暂无曲目","No tracks")) end
end
local function playtrack()
    local file=setname..'.m3u8'
    local k=0
    local exists=false
    local h=io.open(lists..file,"r")
    if h then
        for path in h:lines() do
            k=k+1
            if k==pos then exists=rb.file_exists(path) break end
        end
        h:close()
    end
    if not exists then tip(UI.L("未找到曲目，请检查存储卡","Track missing. Check card.")) return end
    if now()~=0 then rb.audio("stop") end
    if rb.playlist("create",lists:sub(1,-2),file)<0 or rb.playlist("amount")<pos then
        tip(UI.L("无法读取播放列表","Cannot read playlist")) return
    end
    rb.playlist("start",pos-1,0,0)
    wps()
end
local cache,round={}, {5,3,2,1,1}
local function art(key)
    if not key or key=="0" then return missing end
    if not cache[key] then
        local n=0
        for _ in pairs(cache) do n=n+1 end
        if n>=5 then cache={} collectgarbage("collect") end
        cache[key]=(rb.file_exists(DIR..key..".bmp") and read(key)) or missing
    end
    return cache[key]
end
local function album()
    UI.fn.scene("win")
    header(UI.L("专辑","Albums"),pos,#albums)
    local a=albums[pos]
    local prev=art(albums[wrap(pos-1,#albums)][4])
    local cur=art(a[4])
    local following=art(albums[wrap(pos+1,#albums)][4])
    if #albums>1 and prev and following then
        rb.lcd_bitmap_part(prev,72,16,116,8,103,44,84)
        rb.lcd_bitmap_part(following,0,16,116,188,103,44,84)
        for i=1,5 do
            local w=44-round[i]
            rb.lcd_bitmap_part(prev,72,10+i,116,8,97+i,w,1)
            rb.lcd_bitmap_part(prev,72,105-i,116,8,192-i,w,1)
            rb.lcd_bitmap_part(following,44-w,10+i,116,232-w,97+i,w,1)
            rb.lcd_bitmap_part(following,44-w,105-i,116,232-w,192-i,w,1)
        end
    end
    local edge=rgb(187,199,185)
    box(62,90,118,105,rgb(41,56,60))
    for i=1,5 do box(62+round[i],201-i,118-2*round[i],1,rgb(41,56,60)) end
    box(61,85,118,110,edge)
    if cur then rb.lcd_bitmap_part(cur,0,5,116,62,87,116,106) end
    for i=1,5 do
        local d=round[i]
        box(61+d,80+i,118-2*d,1,edge)
        box(61+d,199-i,118-2*d,1,edge)
    end
    for i=1,cur and 5 or 0 do
        local d=round[i]
        rb.lcd_bitmap_part(cur,d,i-1,116,62+d,81+i,116-2*d,1)
        rb.lcd_bitmap_part(cur,d,116-i,116,62+d,198-i,116-2*d,1)
    end
    middle(a[1],222,200,title)
    middle(a[3].."  ·  "..a[2],250,196,small,mist)
    box(51,273,138,2,dim)
    box(51+((pos-1)*126)/math.max(1,#albums-1),272,12,4,leaf)
    hint(UI.L("滑动切换","Browse"),UI.L("确认曲目","Tracks"),UI.L("返回曲库","Library"))
end
local function toggle()
    local a=now()
    if a==0 then wps()
    elseif bit.band(a,2)~=0 then rb.audio("resume") else rb.audio("pause") end
end

-- A UTF-8 text reader. Read one page at a time, keep one book's positions in RAM.
local bookDir="/Books/"
local function scan()
    books={}
    if rb.dir_exists("/Books") then
        local stored={}
        local record=rb.file_exists(DIR.."marks.txt") and io.open(DIR.."marks.txt","r")
        if record then
            for v in record:lines() do
                local id,m=v:match("^(.-)\t(%d+)$")
                if id then stored[id]=tonumber(m) end
            end
            record:close()
        end
        for name,isdir,detail in luadir.dir("/Books",true) do
            if not isdir and name:sub(1,1)~="." and name:sub(-4):lower()==".txt" then
                local rec={name:sub(1,-5),name,detail.size,0}
                local m=stored[name]
                if m and m<rec[3] then rec[4]=m end
                books[#books+1]=rec
            end
        end
        table.sort(books,function(a,b) return a[1]<b[1] end)
    end
    if #books==0 then
        UI.fn.explain(UI.L("我的书架","Bookshelf"),UI.L("书架还是空的","No books yet"),UI.L("请在卡根目录创建 Books","Create /Books on the card"),UI.L("放入 UTF-8 的 TXT 文本","Add UTF-8 text files"),UI.L("再打开书架即可阅读","Reopen Books"))
    else enter('shelf') end
end
local function mark()
    local tmp=DIR.."marks.txt.new"
    local h=io.open(tmp,"w")
    if not h then tip(UI.L("书签保存失败","Bookmark not saved")) return end
    local ok=true
    for _,b in ipairs(books) do
        local offset=b==book and pg.offset or b[4]
        if not h:write(b[2].."\t"..offset.."\n") then ok=false break end
    end
    if not h:close() or not ok or not os.rename(tmp,DIR.."marks.txt") then
        tip(UI.L("书签保存失败","Bookmark not saved")) return
    end
    book[4]=pg.offset
    return true
end

local function progress(a,b)
    if b<=0 then return "0%" end
    if a>=b then return "100%" end
    -- The Rockbox VM uses integer arithmetic. Avoid overflow on large books.
    return (b<=21474836 and a*100/b or math.min(99,a/(b/100))).."%"
end

function UI.booktext(b,offset,count)
    local f=io.open(bookDir..b[2],"r")
    if not f then return end
    local ok,s=pcall(function()
        if f:seek("set",offset)~=offset then return end
        return f:read(count)
    end)
    f:close()
    if not ok or not s then return end
    -- A backwards read can start or end inside a UTF-8 character.
    local first=offset==0 and s:sub(1,3)=="\239\187\191" and 4 or 1
    while first<=#s and s:byte(first)>=128 and s:byte(first)<192 do first=first+1 end
    local last=#s
    while last>0 and s:byte(last)>=128 and s:byte(last)<192 do last=last-1 end
    if last>0 and last+glyph(s,last)-1>#s then s=s:sub(1,last-1) end
    return s,first
end

-- Prefer a word boundary in Latin text. Leave UTF-8 and byte offsets intact.
function UI.wrapword(s,first,k)
    if not s:sub(k,k):match("[%w]") then return k end
    local at=k
    while at>first and s:sub(at-1,at-1):match("[%w'-]") do at=at-1 end
    return at>first and at or k
end

function UI.bookpreview(b)
    if b[5] then return end
    b[5],b[6]="",""
    local s,k=UI.booktext(b,0,384)
    if not s then b[5]=b[3]==0 and UI.L("空白文本","Empty book") or UI.L("无法读取","Cannot read") return end
    s=s:sub(k):gsub("%c+"," "):gsub("^%s+","")
    if s:sub(1,#b[1])==b[1] then s=s:sub(#b[1]+1):gsub("^%s+","") end
    k=1
    rb.lcd_setfont(small)
    for i=5,6 do
        while s:sub(k,k)==" " do k=k+1 end
        local first,w=k,0
        while k<=#s do
            local n=glyph(s,k)
            w=w+rb.font_getstringsize(s:sub(k,k+n-1))
            if w>76 then k=UI.wrapword(s,first,k) break end
            k=k+n
        end
        b[i]=s:sub(first,k-1)
    end
    if b[5]=="" then b[5]=((b[3]-1)/1024+1).." KB" end
end

local function shelf()
    local s=pos-((pos-1)%2)
    local only=not books[s+1]
    bg("v2/books"..(only and 2 or pos-s))
    label(UI.L("我的书架","Bookshelf"),24,53,121,title)
    label(#books..UI.L(" 本",#books==1 and " book" or " books"),186,53,57,small,white,"r")
    for j=0,1 do
        local b=books[s+j]
        if b then
            local x=only and 120 or 66+j*108
            local c=j==0 and brown or ink
            UI.bookpreview(b)
            label(b[1],x,116,77,bold,c,"m")
            label(b[5],x,140,77,small,c,"m")
            label(b[6],x,156,77,small,c,"m")
            label(b[4]==0 and UI.L("未读","Unread") or progress(b[4],b[3]),x,184,77,small,c,"m")
        end
    end
    local b=books[pos]
    middle(b[1],239,192,title)
    middle("TXT    /    "..(b[4]==0 and UI.L("未读","Unread") or UI.L("已读 ","Read  ")..progress(b[4],b[3])),266,190,small)
    hint(UI.L("滑动选书","Browse"),UI.L("阅读","Read"),stack[#stack] and stack[#stack][1]=="home" and UI.L("回首页","Home") or UI.L("返回","Back"))
end

-- With a stop offset, reflow a bounded prefix and retain only the final
-- eight lines. This also works for old byte bookmarks with no RAM history.
local function page(offset,stop)
    local s,k=UI.booktext(book,offset,stop and stop-offset or 1536)
    if not s or k>#s then tip(book[3]==0 and UI.L("空白文本","Empty book") or UI.L("无法读取文本","Cannot read book")) return false end
    local rows,starts={},{}
    while k<=#s and (stop or #rows<8) do
        local first,w=k,0
        while k<=#s do
            local code=s:byte(k)
            if code==10 or code==13 then
                k=k+1
                if code==13 and s:byte(k)==10 then k=k+1 end
                break
            end
            local n=glyph(s,k)
            local ch=s:sub(k,k+n-1)
            local width=rb.font_getstringsize(ch=="\t" and " " or ch,body)
            if w+width>196 and k>first then
                k=UI.wrapword(s,first,k)
                while s:byte(k)==32 do k=k+1 end
                break
            end
            w=w+width
            k=k+n
        end
        if #rows>=8 then table.remove(rows,1) table.remove(starts,1) end
        starts[#starts+1]=(#rows==0 and offset or offset+first-1)
        rows[#rows+1]=s:sub(first,k-1):gsub("[\r\n]",""):gsub("%c"," "):gsub(" +$","")
    end
    pg.lines,pg.offset,pg.next=rows,starts[1],stop or offset+k-1
    return true
end
local function readbook()
    book=books[pos]
    pg={stack={}}
    if page(book[4]) then enter("reader") end
end
local function turn(d)
    local history=pg.stack
    if d>0 then
        if pg.next>=book[3] then tip(UI.L("已到末页","Last page")) return end
        local current=pg.offset
        if page(pg.next) then
            if #history>=256 then table.remove(history,1) end
            history[#history+1]=current
        end
    elseif #history>0 then
        if page(history[#history],pg.offset) then table.remove(history) end
    elseif pg.offset>0 then
        page(math.max(0,pg.offset-1536),pg.offset)
    else tip(UI.L("已到首页","First page")) end
end
local function paper()
    bg("v2/paper")
    label(book[1],22,52,150,title,brown)
    label(progress(pg.next,book[3]),215,52,38,small,brown,"r")
    for i,s in ipairs(pg.lines) do label(s,22,92+(i-1)*23,196,body,brown) end
    hint(UI.L("滑动翻页","Turn page"),UI.L("书签","Bookmark"),UI.L("回书架","Shelf"))
end

-- Show a true confirmation and a separate result, keeping the reader on the stack.
function UI.bookmodal()
    bg("v2/paper")
    local pct=progress(pg.next,book[3])
    label(book[1],22,52,150,title,brown)
    label(pct,215,52,38,small,brown,"r")
    for i=1,math.min(2,#pg.lines) do label(pg.lines[i],22,92+(i-1)*23,196,body,brown) end
    local saved=state=="saved"
    local curve={13,10,8,6,5,4,3,3,2,2,1,1,1}
    for i=0,148 do
        local inset=curve[math.min(i,148-i)+1] or 0
        local x=16+inset
        local v=249-i*28/148
        box(x,131+i,240-2*x,1,rgb(146,124,66))
        box(x,129+i,240-2*x,1,rgb(255,253,232))
        if i>0 and i<148 then box(x+1,129+i,238-2*x,1,rgb(v,v+3,v-3)) end
    end
    middle(saved and UI.L("书签已保存","Bookmark saved") or UI.L("添加书签","Add bookmark"),151,184,title,ink)
    middle(UI.L("阅读进度    ","Progress    ")..pct,178,178,small,dim)
    local row=UI.fn.icon("dialogfocus")
    local y=195+36*(pos-1)
    if row then
        rb.lcd_bitmap_part(row,0,8,198,21,y+8,198,16)
        for n,d in ipairs({7,5,4,3,2,2,1,1}) do
            rb.lcd_bitmap_part(row,d,n-1,198,21+d,y+n-1,198-2*d,1)
            rb.lcd_bitmap_part(row,d,32-n,198,21+d,y+32-n,198-2*d,1)
        end
    end
    middle(saved and UI.L("继续阅读","Keep reading") or UI.L("保存当前位置","Save this page"),211,180,pos==1 and bold or body,ink)
    middle(saved and UI.L("回到书架","Back to shelf") or UI.L("取消","Cancel"),247,180,pos==2 and bold or body,ink)
    hint(UI.L("滑动选择","Scroll"),UI.L("确认","OK"),UI.L("回正文","Read"))
end

-- Distinguish native WPS back from a fresh launch or the side-key overlay.
-- Never write breadcrumbs to the card. Reconstruct from Rockbox's own queue.
local fromHotkey = (_arguments=="home")
local resumeBrowser,confirmTrack,openPlaying,titleText
do
local function trackPath()
    if now()==0 then return end
    require("settings")
    require("rbsettings")
    local p=rb.settings.read("audio_current_track",rb.metadata.mp3_entry.path)
    if type(p)=="string" then
        p=p:gsub("^/<[^>]+>/","/")
        if #p>0 then return p end
    end
end
local function activeSet()
    local f=io.open("/.rockbox/.playlist_control","r")
    if not f then return nil end
    local line=f:read("*l") or ""
    f:close()
    local folder,name=line:match("^P:%d+:([^:]*):([^:]+)%.m3u8")
    if not folder or folder:gsub("^/<[^>]+>/","/").."/"~=lists then return nil end
    if name=="all" or name:match("^[ar]%d+$") then return name end
end
local function findTrack(name,path)
    if not name or not path then return end
    local fh=io.open(lists..name..".m3u8","r")
    if not fh then return end
    local n=0
    for p in fh:lines() do
        n=n+1
        if p==path then fh:close() return n end
    end
    fh:close()
end
local function restoreBrowser()
    local path=trackPath()
    if not path then return end
    local name=activeSet()
    local focusIndex=findTrack(name,path)
    if not focusIndex then name="all" focusIndex=findTrack(name,path) end
    if not focusIndex then return end
    library()
    local section=name:sub(1,1)
    local index=tonumber(name:sub(2))
    for i,item in ipairs(UI.library) do
        if item[3]==(section=="r" and "artists" or name=="all" and "all" or "albums") then pos=i break end
    end
    if name=="all" then
        tracklist("all",UI.L("全部曲目","All tracks"))
    elseif section=="a" and albums[index] then
        enter("albums",index)
        tracklist(name,albums[index][1])
    elseif section=="r" and artists[index] then
        enter("artists",index)
        tracklist(name,artists[index][1])
    else root() return end
    if state=="tracks" and tracks[focusIndex] then pos=focusIndex else root() end
end
resumeBrowser=function()
    if _arguments~="back" then return end
    local success=pcall(restoreBrowser)
    if not success then root() end
end
confirmTrack=function()
    if now()~=0 then
        local ok,path=pcall(trackPath)
        if ok and findTrack(setname,path)==pos and
             (setname=="all" or activeSet()==setname) then wps() return end
    end
    playtrack()
end
openPlaying=function()
    if state=="reader" or state=="shelf" or state=="bookmark" or state=="saved" then toggle()
    elseif state=="albums" then
        tracklist("a"..pos,albums[pos][1])
        if state=="tracks" then confirmTrack() end
    elseif state=="tracks" then confirmTrack()
    else wps() end
end
titleText=function()
    local path=trackPath()
    if not path then return UI.L("暂无播放","Nothing playing") end
    return (path:match("([^/]+)$") or path):gsub("%.[^%.]+$","")
end
end

local watchStart,watchSaved=nil,0
local function stopPress()
    if watchStart then
        watchSaved=watchSaved+rb.current_tick()-watchStart
        watchStart=nil
    else watchStart=rb.current_tick() end
end
local function timerText()
    local t=rb.get_sleep_timer()
    return t>0 and ((t+59)/60)..UI.L(" 分"," min") or UI.L("关闭","Off")
end
local destinations={{UI.L("Pivot 主屏","Pivot Home")},{UI.L("音乐资料库","Music library")},{UI.L("书架","Books")},{UI.L("工具","Tools")},{UI.L("设置","Settings")},{UI.L("快捷设置","Quick settings")}}
local function jump(n)
    root()
    if n==0 then return end
    if n==5 then enter("quick") return end
    pos=n
    if n==1 then library() elseif n==2 then scan() elseif n==3 then enter("tools") else enter("prefs") end
end
local function showMenu()
    if state=="links" then return destinations
    elseif state=="library" then
        return UI.library
    elseif state=="artists" then return artists
    elseif state=="tracks" then return tracks
    end
end
local function formatVolume()
    local v=rb.sound("current",0)
    return string.format("%s%d.%d dB",v<0 and "-" or "",math.abs(v)/10,math.abs(v)%10)
end
local function digits(left,right,y)
    local l=rb.font_getstringsize(left,big)
    local r=rb.font_getstringsize(right,big)
    local x=120+(l-r)/2
    label(left,x-7,y,110,big,white,"r")
    label(right,x+7,y,111,big)
    for _,j in ipairs({-6,8}) do
        box(x-2,y+j-1,5,3,white)
        box(x-1,y+j-2,3,5,white)
    end
end
local function drawLinks()
    local prefix="/.rockbox/wps/PivotGlass/menu-"
    if last_bg~="links" then
        backdrop=nil
        collectgarbage("collect")
        backdrop=read(UI.dirArt.."menu")
        last_bg="links"
    end
    if backdrop then paint(backdrop,0,0,240,320) else box(0,0,240,320,ink) end
    label(UI.L("捷径","Shortcuts"),24,52,174,title)
    if not destinations.focus then
        destinations.focus=rb.read_bmp_file(prefix.."focus.bmp",false,false)
        destinations.row=rb.read_bmp_file(prefix.."row.bmp",false,false)
    end
    for i,v in ipairs(destinations) do
        local y=70+(i-1)*35
        local active=pos==i
        local img=active and destinations.focus or destinations.row
        if img then rb.lcd_bitmap_transparent(img,19,y,202,33)
        elseif active then paint(UI.fn.icon("glassfocus"),21,y,198,32) end
        label(v[1],30,y+16,180,body,active and ink or white)
    end
    hint(UI.L("滑动选择","Scroll"),UI.L("确认打开","Open"),UI.L("返回上级","Back"))
end
-- FiiO M3K 1.2 / Render within a single 240x320 RGB565 surface.
do
local U=UI
U.fn={}
function U.fn.flag(x) return x==true or tonumber(x)==1 end
U.fn.setting=UI.setting
-- The selected Rockbox theme is the sole source of truth. Preview only.
local styles={"PivotLeaf","PivotCoral"}
U.themeIndex=nil
for i,name in ipairs(styles) do
    if name==U.fn.setting("wps_file","") then U.themeIndex=i break end
end
U.dirArt=U.themeIndex==2 and "v2/c/" or "v2/"
function U.fn.themeHelp(index)
    enter("themehelp",index or 1)
end
function U.fn.themeHelpView()
    U.fn.scene("win")
    U.fn.caption(UI.L("切换主题","Change theme"))
    middle(pos==2 and "Pivot Coral" or "Pivot Leaf",106,195,title,leaf)
    middle(UI.L("在系统主菜单中打开","Open Rockbox settings"),151,200,body,mist)
    middle(UI.L("设置 → 主题设置 → 主题","Theme Settings  /  Themes"),184,202,body)
    middle(UI.L("选好后重新打开 Pivot","Select a theme, reopen Pivot"),217,201,body,mist)
    hint("",UI.L("进入系统","Rockbox"),U.themeIndex and UI.L("返回上级","Back") or UI.L("退出","Exit"))
end
function U.home()
    U.fn.scene('home'..pos)
    label(UI.L("快捷方式","Shortcuts"),24,46,114,small)
    label("0"..pos.." / 04",216,46,90,small,white,"r")
    middle(({UI.L("音乐","Music"),UI.L("书架","Books"),UI.L("工具","Tools"),UI.L("设置","Settings")})[pos],183,193,title)
    middle(({UI.L("文件浏览  ·  正在播放","Files  ·  Now Playing"),UI.L("便笺  ·  阅读  ·  书签","Shelf  ·  Reader  ·  Bookmarks"),UI.L("文件  ·  插件  ·  时钟","Files  ·  Plugins  ·  Clock"),UI.L("声音  ·  显示  ·  系统","Sound  ·  Display  ·  System")})[pos],211,200,small)
    hint(UI.L("滑动选择","Scroll"),UI.L("确认打开","Open"),UI.L("播放界面","Player"))
end

function U.fn.vol()
    local v=rb.sound("current",0)
    return (v<0 and "-" or "")..(math.abs(v)/10)..(v%10==0 and "" or "."..math.abs(v)%10).." dB"
end
function U.fn.light() return U.light or U.fn.setting("brightness",50) end
function U.fn.eq() if U.eq~=nil then return U.eq end return U.fn.flag(U.fn.setting("eq_enabled",false)) end
function U.fn.shuffle() return U.fn.flag(U.fn.setting("playlist_shuffle",false)) end
function U.fn.cycle() return ({UI.L("顺序","Off"),UI.L("全部","All"),UI.L("单曲","One"),UI.L("随机","Shuffle"),"A-B"})[1+U.fn.setting("repeat_mode",0)] or UI.L("其他","Other") end
function U.fn.yn(b) return b and UI.L("开","On") or UI.L("关","Off") end
function U.fn.pct(b) return b and b>=0 and b.."%" or "--" end
function U.fn.getDate()
    local tm=UI.date("*t")
    if not UI.zh then
        local day=({"Sun","Mon","Tue","Wed","Thu","Fri","Sat"})[tm.wday+1]
        local month=({"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"})[tm.month+1]
        return day..",  "..month.." "..tm.day
    end
    return string.format("%d 月 %d 日    星期%s",tm.month+1,tm.day,({"日","一","二","三","四","五","六"})[tm.wday+1] or "")
end
function U.fn.icon(n)
    if not U.cache[n] then U.cache[n]=read(U.dirArt..n) end
    return U.cache[n]
end
function U.fn.scene(s)
    if last_bg~=U.dirArt..s then U.cache={} end
    bg(U.dirArt..s)
end
function U.fn.caption(s,sub)
    label(s,24,52,sub and 126 or 192,title)
    if sub then label(sub,216,52,65,small,mist,"r") end
end
function U.fn.toggleView(on)
    paint(U.fn.icon(U.fn.flag(on) and "on" or "off"),162,40,54,28)
    label(U.fn.yn(on),on and 178 or 197,53,23,small,white,"m")
end
function U.fn.numeric(s,y)
    middle(s,y,203,U.num)
end
function U.fn.restorePreview()
    if U.light~=nil then rb.backlight_brightness_set() U.light=nil end
    if U.eq~=nil then rb.dsp_eq_enable(U.fn.flag(U.fn.setting("eq_enabled",0))) U.eq=nil end
end
function U.clear()
    U.dir=nil U.cache={} U.mode=nil U.notice=nil U.game=nil
    U.fn.restorePreview()
end
function U.before(k)
    if k=="sleep" then U.mins=30 U.edited=false end
    if k=="brightness" then U.oldLight=U.light end
    if k=="eq" then U.eqPage=1 end
    if k=="quick" then U.q=1 end
end
function U.depart()
    if state=="brightness" and U.light~=U.oldLight then
        U.light=U.oldLight
        if U.light then rb.backlight_brightness_set(U.light) else rb.backlight_brightness_set() end
    elseif state=="folder" then U.dir=U.dir and U.dir.parent end
end
U.cache={}
U.fn.menus={
  tools={"tools",UI.L("工具","Tools"),111,44,true,{UI.L("文件浏览","Files"),"files"},{UI.L("游戏与插件","Games & plugins"),"plugins"},{UI.L("时钟","Clock"),"clock"},{UI.L("秒表","Stopwatch"),"stopwatch"}},
  files={"files",UI.L("文件浏览","Files"),87,44,true,{UI.L("音乐","Music"),"musicdir"},{UI.L("电子书","Books"),"bookdir"},{UI.L("播放列表","Playlists"),"listdir"},{UI.L("主题","Themes"),"theme"}},
  plugins={"plugins",UI.L("游戏与插件","Games & plugins"),86,45,true,{UI.L("时钟","Clock"),"clock"},{UI.L("秒表","Stopwatch"),"stopwatch"},{UI.L("文本阅读器","Text reader"),"bookdir"},{UI.L("游戏","Games"),"games"}},
  prefs={"prefs",UI.L("设置","Settings"),99,37,false,{UI.L("声音","Sound"),"sound"},{UI.L("播放设置","Playback"),"playopts"},{UI.L("显示","Display"),"display"},{UI.L("系统","System"),"system"},{UI.L("关机","Power off"),"power"}},
  sound={"sound",UI.L("声音","Sound"),117,48,false,{UI.L("音量","Volume"),"volume",U.fn.vol},{UI.L("均衡器","Equalizer"),"eq"},{UI.L("播放设置","Playback"),"playopts"}},
  display={"display",UI.L("显示","Display"),117,48,false,{UI.L("屏幕亮度","Brightness"),"brightness",function()return U.fn.light().."%" end},{UI.L("主题","Themes"),"theme"},{UI.L("锁定预览","Lock preview"),"glance"}},
  playopts={"win",UI.L("播放设置","Playback"),78,40,false,{UI.L("循环模式","Repeat"),"repeatinfo",U.fn.cycle},{UI.L("随机播放","Shuffle"),"shuffleinfo",function()return U.fn.yn(U.fn.shuffle()) end},{UI.L("播放队列","Queue"),"queue"},{UI.L("睡眠定时","Sleep timer"),"sleep"}},
  system={"win",UI.L("系统","System"),78,40,false,{UI.L("语言","Language"),"language",function()return UI.L("简体中文","English") end},{UI.L("睡眠定时","Sleep timer"),"sleep",timerText},{UI.L("关于播放器","About"),"about"},{UI.L("USB 连接","USB"),"usb"},{UI.L("电池状态","Battery"),"battery"},{fromHotkey and UI.L("返回播放","Back to player") or UI.L("系统主菜单","Rockbox menu"),"native"}},
}
function U.fn.panel(m)
    U.fn.scene(m[1])
    if m[1]=="win" or state=="files" or state=="plugins" then U.fn.caption(m[2],state=="files" and UI.L("根目录","Root") or nil)
    else label(m[2],80,65,136,title) end
    local first=math.max(1,pos-4)
    for i=first,math.min(#m-5,first+4) do
        local item=m[i+5]
        local y=m[3]+(i-first)*m[4]
        local sel=pos==i
        if sel then paint(U.fn.icon(m[5] and (state..i) or (m[1]=="win" and "selector" or "glassfocus")),21,y,198,32)
        elseif i<#m-5 and pos~=i+1 then box(29,y+16+m[4]/2,182,1,dim) end
        local val=item[3] and item[3]() or "›"
        local x=m[5] and 64 or 32
        label(item[1],x,y+16,206-x-rb.font_getstringsize(val,body)-5,sel and bold or body,sel and ink or white)
        label(val,209,y+16,85,item[3] and small or title,sel and ink or mist,"r")
    end
    if state=="playopts" then middle(U.fn.shuffle() and UI.L("随机播放","Shuffle") or UI.L("按播放列表顺序播放","Playlist order"),263,184,small,mist) end
    hint(UI.L("滑动选择","Scroll"),UI.L("确认打开","Open"),UI.L("返回上级","Back"))
end
U.fn.dot={{118,84,4},{133,87,2},{147,91,2},{160,98,2},{170,108,2},{178,119,4},{185,133,2},{188,147,2},{188,161,2},{185,175,2},{178,188,4},{170,200,2},{160,210,2},{147,217,2},{133,221,2},{118,222,4},{105,221,2},{91,217,2},{78,210,2},{68,200,2},{58,188,4},{53,175,2},{50,161,2},{50,147,2},{53,133,2},{58,119,4},{68,108,2},{78,98,2},{91,91,2},{105,87,2}}
function U.fn.watch()
    U.fn.scene("watch")
    local ticks=watchSaved+(watchStart and rb.current_tick()-watchStart or 0)
    local frac=ticks%6000
    U.fn.caption(UI.L("秒表","Stopwatch"),watchStart and UI.L("计时中","Running") or (ticks>0 and UI.L("已暂停","Paused") or UI.L("就绪","Ready")))
    local lights=watchStart and 1+frac/200 or ticks>0 and 1+frac/200 or 0
    for i=1,lights do
        local x,y,w=unpack(U.fn.dot[i])
        rb.lcd_bitmap_part(U.fn.icon("lit"),x-48,y-82,144,x,y,w,w)
    end
    local t=string.format("%02d:%02d.%02d",ticks/6000,(ticks/100)%60,ticks%100)
    if ticks>=600000 then t=string.format("%02d:%02d:%02d",(ticks/360000)%100,ticks/6000%60,ticks/100%60) end
    U.fn.numeric(t,155)
    middle(watchStart and UI.L("计时中","Running") or (ticks>0 and UI.L("已暂停","Paused") or UI.L("待开始","Ready")),184,131,small,mist)
    middle(watchStart and UI.L("暂停计时","Pause") or (ticks>0 and UI.L("继续计时","Resume") or UI.L("开始计时","Start")),264,180,bold,rgb(194,241,134))
    hint(ticks>0 and UI.L("向左归零","Reset") or "",watchStart and UI.L("确认暂停","Pause") or (ticks>0 and UI.L("确认继续","Resume") or UI.L("确认开始","Start")),UI.L("返回上级","Back"))
end
function U.fn.clock()
    U.fn.scene("time")
    label(UI.L("时钟","Clock"),24,52,131,title)
    digits(UI.date("%H"),UI.date("%M"),131)
    middle(U.fn.getDate(),177,202,body)
    middle(UI.L("打开秒表","Open stopwatch"),251,150,bold)
    hint("",UI.L("确认秒表","Stopwatch"),UI.L("返回上级","Back"))
end
function U.fn.glance()
    local playing=now()
    U.fn.scene(playing==0 and "glance" or "glanceplay")
    digits(UI.date("%H"),UI.date("%M"),82)
    middle(U.fn.getDate(),122,204,small)
    local ok,name=pcall(titleText)
    label(ok and name or UI.L("音乐","Music"),81,173,134,bold)
    label(playing==0 and UI.L("音乐  /  FiiO M3K","Music  /  FiiO M3K") or (bit.band(playing,2)~=0 and UI.L("已暂停","Paused") or UI.L("正在播放","Now Playing")),81,197,135,small,mist)
    middle(UI.L("确认返回","Back"),270,190,small)
    hint("",UI.L("时钟预览","Clock"),UI.L("返回上级","Back"))
end
function U.fn.slider()
    local b=state=="brightness"
    U.fn.scene(state)
    U.fn.caption(b and UI.L("屏幕亮度","Brightness") or UI.L("播放音量","Volume"))
    local min,max=rb.sound("min",0),rb.sound("max",0)
    local x=b and U.fn.light() or ((rb.sound("current",0)-min)*100/math.max(1,max-min))
    U.fn.numeric(b and x.."%" or U.fn.vol(),185)
    local w=math.max(6,math.min(188,(x*194)/100))
    rb.lcd_bitmap_part(U.fn.icon("bar"),0,0,194,23,218,w,6)
    paint(U.fn.icon("knob"),13+w,212,20,20)
    label(b and UI.L("暗","Min") or "-",23,244,35,body,mist)
    label(b and UI.L("亮","Max") or "+",216,244,35,body,mist,"r")
    local ok,track=pcall(titleText)
    middle(b and UI.L("本次预览  ·  退出后恢复","Preview until you exit") or (ok and track or UI.L("当前音量","Current volume")),271,190,small,mist)
    hint(UI.L("滑动调节","Adjust"),b and UI.L("保留预览","Keep") or UI.L("确认完成","Done"),b and UI.L("取消预览","Cancel") or UI.L("返回上级","Back"))
end
function U.fn.sleep()
    U.fn.scene("sleep")
    local left=rb.get_sleep_timer()
    local active=left>0
    U.fn.caption(UI.L("睡眠定时","Sleep timer"))
    U.fn.toggleView(active)
    local s=U.edited and (U.mins..UI.L(" 分钟"," min")) or active and ((left+59)/60)..UI.L(" 分钟"," min") or UI.L("定时已关闭","Timer off")
    middle(s,196,201,title)
    local t=UI.date("*t")
    local untilmin=(t.hour*60+t.min+(left+t.sec)/60)%1440
    middle(U.edited and UI.L("确认应用新时长","Press OK to apply") or active and string.format(UI.L("将在 %02d:%02d 停止播放","Playback ends at %02d:%02d"),untilmin/60,untilmin%60) or UI.L("确认键开启 30 分钟定时","Press OK for 30 min"),235,204,small,mist)
    hint(UI.L("滑动选时","Adjust"),U.edited and UI.L("确认应用","Apply") or active and UI.L("确认关闭","Turn off") or UI.L("确认开启","Start"),UI.L("返回上级","Back"))
end
function U.fn.systeminfo()
    local name=state
    U.fn.scene(name)
    if name=="about" then
        U.fn.caption(UI.L("关于播放器","About"))
        middle("FiiO M3K",163,196,title)
        for i,v in ipairs({{UI.L("显示","Display"),"240 × 320"},{UI.L("主题","Themes"),"Pivot 1.2"},{UI.L("界面语言","Language"),UI.L("简体中文","English")}}) do
            local y=166+33*i
            label(v[1],29,y,67,small,mist)
            label(v[2],211,y,126,body,white,"r")
            if i<3 then box(29,y+16,182,1,dim) end
        end
    elseif name=="language" then
        U.fn.caption(UI.L("语言","Language"))
        label(UI.L("简体中文","English"),32,102,123,bold,ink)
        label(UI.L("当前","Active"),210,102,56,small,ink,"r")
        middle(UI.L("跟随 Rockbox 系统语言","Follows Rockbox language"),152,196,small,mist)
        middle(UI.L("设置 → 常规设置","Settings  /  General Settings"),183,196,body)
        middle(UI.L("选择语言后重新打开 Pivot","Language  /  Reopen Pivot"),213,196,small,mist)
    elseif name=="usb" then
        U.fn.caption(UI.L("USB 连接","USB"))
        local ok,c=pcall(rb.usb_inserted)
        middle(ok and (U.fn.flag(c) and UI.L("已接入 USB","USB connected") or UI.L("未接入 USB","USB offline")) or UI.L("USB 使用说明","USB transfer"),175,193,title)
        middle(UI.L("传输完成后，请先安全弹出","Eject safely after transfer"),203,198,small,mist)
        middle(UI.L("返回系统","System"),252,165,bold,ink)
    elseif name=="battery" then
        local n=rb.battery_level()
        U.fn.caption(UI.L("电池状态","Battery"))
        if n>0 then box(82,103,math.min(72,(72*n+49)/100),26,n<15 and rgb(248,117,79) or leaf) end
        middle(UI.L("电量  ","Battery  ")..U.fn.pct(n),172,193,title)
        local ok,v=pcall(rb.battery_voltage)
        middle(n>=0 and n<15 and UI.L("请连接电源充电","Connect a charger") or ok and v and v>0 and (v.." mV") or UI.L("电池信息","Battery info"),201,186,small,mist)
        middle(UI.L("知道了","OK"),252,165,bold,ink)
    end
    hint("",UI.L("确认完成","Done"),UI.L("返回系统","System"))
end
function U.fn.equalizer()
    U.fn.scene("eq")
    U.fn.caption(UI.L("均衡器","Equalizer"))
    U.fn.toggleView(U.fn.eq())
    local bands=U.fn.setting("eq_band_settings",{})
    for i=0,4 do
        local b=bands[i+(U.eqPage-1)*5]
        if b then
            local v=(tonumber(b.gain) or 0)%65536
            if v>=32768 then v=v-65536 end
            local x=39+i*40
            local offset=math.min(43,math.max(-43,43*v/120))
            local s=(v>0 and "+" or v<0 and "-" or "")..(math.abs(v)/10)..(v%10==0 and "" or "."..(math.abs(v)%10))
            label(s,x,99,39,small,U.fn.eq() and leaf or mist,"m")
            box(x-2,168-offset,4,49+offset,U.fn.eq() and leaf or rgb(125,155,151))
            paint(U.fn.icon("fader"),x-10,162-offset,20,12)
            local f=b.cutoff
            label(f>=1000 and f%1000==0 and (f/1000).."k" or tostring(f),x,239,39,small,white,"m")
        end
    end
    middle((U.eq~=nil and UI.L("试听","Preview") or UI.L("增益","Gain")).."  /  dB     "..U.eqPage.." / 2",268,176,small,mist)
    hint(UI.L("左右翻页","Page"),UI.L("确认试听","Test"),UI.L("返回声音","Sound"))
end
function U.fn.theme()
    U.fn.scene("theme"..pos)
    U.fn.caption(UI.L("主题","Themes"))
    for i=1,2 do
        local x=68+(i-1)*104
        label(UI.L("音乐","Music"),x,156,83,small,white,"m")
        label(i==1 and UI.L("绿叶","Leaf") or UI.L("经典珊瑚","Coral"),x,229,96,bold,pos==i and leaf or white,"m")
    end
    middle(pos==U.themeIndex and UI.L("当前主题","Active theme") or UI.L("确认预览，再按查看切换方法","Preview, then OK for help"),268,204,small,mist)
    hint(UI.L("滑动选择","Scroll"),UI.L("确认预览","Preview"),UI.L("返回上级","Back"))
end
function U.fn.preview()
    U.fn.scene("preview"..pos)
    label(UI.L("快捷方式","Shortcuts"),24,46,114,small)
    label("01 / 04",216,46,90,small,white,"r")
    middle(UI.L("音乐","Music"),183,194,title)
    middle(UI.L("文件浏览  ·  正在播放","Files  ·  Now Playing"),211,200,small)
    hint(UI.L("左右预览","Browse"),UI.L("切换方法","How to"),UI.L("返回上级","Back"))
end
function U.fn.quick()
    U.fn.scene("quick"..U.q)
    U.fn.caption(UI.L("快捷设置","Quick settings"),"M3K")
    local t={{UI.L("随机播放","Shuffle"),U.fn.yn(U.fn.shuffle()),120,72},{UI.L("屏幕亮度","Brightness"),U.fn.pct(U.fn.light()),67,147},{UI.L("睡眠定时","Sleep timer"),timerText(),177,147},{UI.L("循环模式","Repeat"),U.fn.cycle(),120,222}}
    for i,v in ipairs(t) do
        label(v[1],v[3],v[4]+18,96,small,U.q==i and ink or white,"m")
        label(v[2],v[3],v[4]+42,96,body,U.q==i and ink or leaf,"m")
    end
    hint(UI.L("方向选择","Select"),UI.L("确认打开","Open"),UI.L("返回上级","Back"))
end
function U.fn.power()
    U.fn.scene("power")
    middle(UI.L("关闭播放器？","Power off?"),156,200,title,ink)
    middle(UI.L("播放将停止","Playback will stop"),185,181,small,dim)
    paint(U.fn.icon("dialogfocus"),21,203+38*(pos-1),198,32)
    middle(UI.L("取消","Cancel"),219,170,bold,ink)
    middle(UI.L("关机","Power off"),257,170,body,rgb(147,40,28))
    hint(UI.L("滑动选择","Scroll"),pos==1 and UI.L("确认取消","Cancel") or UI.L("确认关机","Power off"),UI.L("返回设置","Settings"))
end
function U.fn.notice()
    U.fn.scene("win")
    local item=U.notice
    U.fn.caption(item[1])
    middle(item[2],115,204,title)
    for j=3,#item do middle(item[j],115+(j-2)*34,201,body,mist) end
    hint("",UI.L("确认完成","Done"),UI.L("返回上级","Back"))
end
function U.fn.explain(...)
    U.notice={...}
    enter("notice")
end
function U.fn.folder(path)
    if not rb.dir_exists(path) then tip(UI.L("目录不存在","Folder missing")) return end
    local rows={}
    local audio={mp3=true,wav=true,ogg=true,flac=true,m4a=true,aac=true,ape=true,wma=true,opus=true}
    for n,isdir in luadir.dir(path) do
        local hidden=n:sub(1,1)=="." or n:sub(1,1)=="<" or n=="System Volume Information" or n=="$RECYCLE.BIN"
        if not hidden and (isdir or audio[(n:match("%.([^%.]+)$") or ""):lower()]) then
            rows[#rows+1]={n,isdir and UI.L("目录","Folder") or "",isdir}
        end
    end
    if #rows==0 then
        U.fn.explain(UI.L("文件浏览","Files"),UI.L("这里没有音乐","No music here"),UI.L("请在卡根目录创建 MUSIC","Create /MUSIC on the card"),UI.L("放入自己的音频文件","Copy your audio files"),UI.L("再打开文件浏览","Reopen Files"))
        return
    end
    table.sort(rows,function(a,b) if a[3]~=b[3] then return a[3] end return a[1]<b[1] end)
    U.dir={rows=rows,path=path,parent=U.dir}
    enter("folder")
end
function U.fn.catalogMenu()
    U.fn.scene("win")
    local r=state=="folder" and U.dir.rows or albums
    U.fn.caption(state=="folder" and (U.dir.path:match("[^/]+$") or UI.L("音乐文件夹","Music folder")) or UI.L("播放列表","Playlists"),pos.." / "..#r)
    rows(r,90,34,6)
    hint(UI.L("滑动选择","Scroll"),UI.L("确认打开","Open"),UI.L("返回上级","Back"))
end
U.fn.custom={themehelp=U.fn.themeHelpView,clock=U.fn.clock,stopwatch=U.fn.watch,glance=U.fn.glance,volume=U.fn.slider,brightness=U.fn.slider,eq=U.fn.equalizer,sleep=U.fn.sleep,
 battery=U.fn.systeminfo,language=U.fn.systeminfo,usb=U.fn.systeminfo,about=U.fn.systeminfo,theme=U.fn.theme,preview=U.fn.preview,quick=U.fn.quick,
 power=U.fn.power,notice=U.fn.notice,folder=U.fn.catalogMenu,listdir=U.fn.catalogMenu}
function U.draw()
    if U.fn.menus[state] then U.fn.panel(U.fn.menus[state]) else U.fn.custom[state]() end
end
function U.step(d)
    if U.fn.menus[state] then pos=wrap(pos+d,#U.fn.menus[state]-5)
    elseif state=="volume" then volume(-d)
    elseif state=="brightness" then U.light=math.min(100,math.max(1,U.fn.light()-d*5)) rb.backlight_brightness_set(U.light)
    elseif state=="sleep" then U.mins=15*wrap(U.mins/15+d,8) U.edited=true
    elseif state=="eq" then U.eqPage=3-U.eqPage
    elseif state=="theme" or state=="preview" or state=="power" then pos=3-pos
    elseif state=="folder" then pos=wrap(pos+d,#U.dir.rows)
    elseif state=="listdir" then pos=wrap(pos+d,#albums)
    elseif state=="quick" then U.q=wrap(U.q+d,4) end
end
function U.fn.route(n)
    if n=="musicdir" then U.fn.folder(rb.dir_exists("/MUSIC") and "/MUSIC" or "/")
    elseif n=="rootdir" then U.fn.folder("/")
    elseif n=="import" then U.fn.explain(UI.L("导入音乐","Add music"),UI.L("存储卡  /  MUSIC","SD card  /  MUSIC"),UI.L("在卡根目录创建 MUSIC","Create /MUSIC on the card"),UI.L("放入音频或专辑文件夹","Add tracks or albums"),UI.L("从文件浏览选择歌曲","Open a track in Files"))
    elseif n=="all" then tracklist("all",UI.L("全部曲目","All tracks"))
    elseif n=="albums" or n=="artists" then enter(n)
    elseif n=="playing" then wps()
    elseif n=="home" then root()
    elseif n=="bookdir" then scan()
    elseif n=="listdir" then
        UI.index()
        if #albums>0 then enter("listdir")
        else U.fn.explain(UI.L("播放列表","Playlists"),UI.L("暂无专辑列表","No albums"),UI.L("请在文件浏览中选择音乐","Play music from Files"),UI.L("或使用系统的播放列表","or open Rockbox playlists")) end
    elseif n=="native" then if fromHotkey then wps() else native() end
    elseif n=="theme" then enter("theme",U.themeIndex)
    elseif n=="games" then U.fn.explain(UI.L("游戏","Games"),UI.L("已安装的游戏","Installed games"),UI.L("系统主菜单 → 插件","Rockbox  /  Plugins"),UI.L("选择游戏并打开","Choose Games"),UI.L("播放页长按左上进系统","Pick a game to play"))
    elseif n=="repeatinfo" then U.fn.explain(UI.L("循环模式","Repeat"),U.fn.cycle(),UI.L("在系统主菜单打开","In the Rockbox menu"),UI.L("设置 → 播放设置","Settings  /  Playback"),UI.L("选择「重复」调整","Choose Repeat"))
    elseif n=="shuffleinfo" then U.fn.explain(UI.L("随机播放","Shuffle"),U.fn.yn(U.fn.shuffle()),UI.L("在系统主菜单打开","In the Rockbox menu"),UI.L("设置 → 播放设置","Settings  /  Playback"),UI.L("选择「随机播放」调整","Choose Shuffle"))
    elseif n=="queue" then
        if now()~=0 then wps() else U.fn.explain(UI.L("播放队列","Queue"),UI.L("暂无播放","Nothing playing"),UI.L("开始播放后","Start playback"),UI.L("轻触中央查看队列","Tap center for the queue")) end
    else enter(n) end
end
function U.select()
    if U.fn.menus[state] then U.fn.route(U.fn.menus[state][pos+5][2])
    elseif state=="folder" then
        local r=U.dir.rows[pos]
        local p=(U.dir.path=="/" and "" or U.dir.path).."/"..r[1]
        if r[3] then U.fn.folder(p)
        elseif rb.file_exists(p) then
            local mode=rb.playlist("amount")>0 and rb.PLAYLIST_REPLACE or rb.PLAYLIST_INSERT_LAST
            local slot=rb.playlist("insert_track",p,mode,false,true)
            if slot<0 or slot>=rb.playlist("amount") then tip(UI.L("无法打开文件","Cannot open file"))
            else rb.playlist("start",slot,0,0) wps() end
        else tip(UI.L("未找到文件","File not found")) end
    elseif state=="listdir" then tracklist("a"..pos,albums[pos][1])
    elseif state=="clock" then enter("stopwatch")
    elseif state=="stopwatch" then stopPress()
    elseif state=="power" then
        if pos==2 then rb.sys_poweroff() end
        pop()
    elseif state=="brightness" then U.oldLight=U.light pop()
    elseif state=="eq" then U.eq=not U.fn.eq() rb.dsp_eq_enable(U.eq)
    elseif state=="sleep" then
        local mins=U.edited and U.mins or rb.get_sleep_timer()>0 and 0 or 30
        rb.set_sleeptimer_duration(mins)
        U.mins=mins>0 and mins or 30 U.edited=false
    elseif state=="theme" then enter("preview",pos)
    elseif state=="preview" then U.fn.themeHelp(pos)
    elseif state=="themehelp" then native()
    elseif state=="quick" then U.fn.route(({"shuffleinfo","brightness","sleep","repeatinfo"})[U.q])
    else pop() end
end
function U.special(key)
    if state=="quick" then
        if key==B.BUTTON_UP then U.q=1
        elseif key==B.BUTTON_LEFT then U.q=2
        elseif key==B.BUTTON_RIGHT then U.q=3
        elseif key==B.BUTTON_DOWN then U.q=4
        else return false end
        return true
    elseif state=="stopwatch" and key==B.BUTTON_RIGHT then stopPress() return true
    elseif (state=="brightness" or state=="volume") and (key==B.BUTTON_LEFT or key==B.BUTTON_RIGHT) then
        U.step(key==B.BUTTON_RIGHT and -1 or 1) return true
    end
    return false
end
end

local function draw()
    local menu=showMenu()
    if state=="home" then UI.home()
    elseif state=="shelf" then shelf()
    elseif state=="reader" then paper()
    elseif state=="bookmark" or state=="saved" then UI.bookmodal()
    elseif state=="albums" then album()
    elseif state=="library" then
        UI.fn.scene("library") label(UI.L("音乐资料库","Music library"),80,65,136,title) rows(menu,114,37,5)
        hint(UI.L("滑动选择","Scroll"),UI.L("确认打开","Open"),UI.L("返回上级","Back"))
    elseif state=="links" then drawLinks()
    elseif state=="artists" or state=="tracks" then
        UI.fn.scene("win")
        header(state=="artists" and UI.L("艺术家","Artists") or heading,pos,#menu)
        rows(menu,90,34,6)
        hint(UI.L("滑动选择","Scroll"),state=="tracks" and UI.L("确认播放","Play") or UI.L("查看歌曲","Tracks"),UI.L("返回上级","Back"))
    else UI.draw() end
    bar()
    rb.lcd_update()
end
local function forward()
    if state=="home" then
        jump(pos)
    elseif state=="links" then jump(pos-1)
    elseif state=="library" then
        UI.fn.route(UI.library[pos][3])
    elseif state=="artists" then tracklist("r"..pos,artists[pos][1])
    elseif state=="albums" then tracklist("a"..pos,albums[pos][1])
    elseif state=="tracks" then confirmTrack()
    elseif state=="shelf" then readbook()
    elseif state=="reader" then enter("bookmark")
    elseif state=="bookmark" then
        if pos==2 then pop() elseif mark() then state="saved" pos=1 end
    elseif state=="saved" then
        local p=pos
        pop()
        if p==2 then pop() end
    else UI.select() end
end
local function step(d)
    local menu=showMenu()
    if menu then pos=wrap(pos+d,#menu)
    elseif state=="home" then pos=wrap(pos+d,4)
    elseif state=="albums" then pos=wrap(pos+d,#albums)
    elseif state=="shelf" then pos=wrap(pos+d,#books)
    elseif state=="reader" then turn(d)
    elseif state=="bookmark" or state=="saved" then pos=3-pos
    else UI.step(d) end
end
local function handle(key)
    if state=="themehelp" then
        if key==B.BUTTON_SELECT then native()
        elseif key==B.BUTTON_BACK then
            if UI.themeIndex then pop() else native() end
        end
        return
    end
    if UI.special(key) then return end
    if state=="glance" then
        if key==B.BUTTON_MENU then enter("links")
        elseif key==B.BUTTON_BACK or key==B.BUTTON_SELECT or key==B.BUTTON_LEFT or key==B.BUTTON_RIGHT then pop()
        elseif key==B.BUTTON_PLAY then toggle()
        elseif key==B.BUTTON_VOL_UP then volume(1)
        elseif key==B.BUTTON_VOL_DOWN then volume(-1) end
        return
    end
    if key==B.BUTTON_UP or key==B.BUTTON_SCROLL_BACK then step(-1)
    elseif key==B.BUTTON_DOWN or key==B.BUTTON_SCROLL_FWD then step(1)
    elseif key==B.BUTTON_SELECT then forward()
    elseif key==B.BUTTON_BACK then if state=="home" then enter("glance") else pop() end
    elseif key==B.BUTTON_MENU then if state=="links" then pop() else enter("links") end
    elseif key==B.BUTTON_PLAY then openPlaying()
    elseif key==B.BUTTON_VOL_UP then volume(1)
    elseif key==B.BUTTON_VOL_DOWN then volume(-1)
    elseif key==B.BUTTON_LEFT or key==B.BUTTON_RIGHT then
        local d=key==B.BUTTON_LEFT and -1 or 1
        if state=="stopwatch" and d<0 then watchStart=nil watchSaved=0
        elseif state=="tracks" or state=="artists" then step(d*6)
        elseif state=="albums" then step(d*5)
        else step(d) end
    end
end
local function run()
    local direct=(_arguments or ""):match("^jump([1-5])$")
    if not UI.themeIndex then UI.fn.themeHelp(1)
    elseif direct then jump(tonumber(direct)) else resumeBrowser() end
    local held=false
    local dirty,stamp=true,-1
    while not exit do
        local tick=rb.current_tick()
        if volumeText and tick>=volumeExpiry then volumeText=nil dirty=true end
        if dirty or stamp~=tick/500 or (state=="stopwatch" and watchStart) then
            draw()
            stamp=tick/500
            dirty=false
        end
        local b=rb.button_get_w_tmo((state=="stopwatch" and watchStart) and 5 or 35)
        if b<0 then
            if rb.default_event_handler(b)==rb.SYS_USB_CONNECTED then leave(rb.PLUGIN_USB_CONNECTED) end
        elseif b>0 then
            local key=bit.band(b,B.BUTTON_MAIN)
            if key==B.BUTTON_PLAY then
                if bit.band(b,B.BUTTON_REL)~=0 then
                    if held then handle(key) end
                    held=false
                    dirty=true
                elseif bit.band(b,B.BUTTON_REPEAT)~=0 then
                    if held then if UI.themeIndex then root() end held=false dirty=true end
                else held=true end
            elseif bit.band(b,B.BUTTON_REL)==0 and (bit.band(b,B.BUTTON_REPEAT)==0 or
                key==B.BUTTON_UP or key==B.BUTTON_DOWN or key==B.BUTTON_SCROLL_FWD or key==B.BUTTON_SCROLL_BACK or
                key==B.BUTTON_VOL_UP or key==B.BUTTON_VOL_DOWN) then
                if key==B.BUTTON_POWER then
                    if state=="glance" then pop() else enter("glance") end
                else handle(key) end
                dirty=true
            end
        end
    end
end
local ok,err=pcall(run)
UI.clear()
cleanup()
if not ok then
    rb.splash(350,tostring(err))
    exit=rb.PLUGIN_GOTO_ROOT
end
os.exit(exit or rb.PLUGIN_GOTO_ROOT)
