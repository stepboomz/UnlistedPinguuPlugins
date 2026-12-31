-- Only localize presentation. Config keys, filter values and search labels stay English.
local T = {}
local ui, im = core.ui.kit, core.imgui
local D = require("draw")
local labels
local key = "pilot_language"
local enabled = core.storage.get(key) ~= "en"

function T.selector()
    local changed, i = ui.segmented("pilot_ui_language", {"TH", "EN"}, enabled and 1 or 2)
    if changed then
        enabled = i == 1
        core.storage.set(key, enabled and "th" or "en")
    end
end

local function lookup(label)
    if not enabled or type(label) ~= "string" then return nil end
    if not labels then
        local ok, data = pcall(require, "thai_data")
        labels = ok and data or {}
        if not ok then core.log_warning("Thai labels: " .. tostring(data)) end
    end
    return labels[label]
end

local function paint(p, row, x, y, width, color, sy)
    sy = sy or 1
    local opts = {color=color}
    local scale = math.min(sy, width / row[1])
    local data = row[3]
    if not data then
        local src = row[2]
        data = table.create(#src/5*4)
        for i=1,#src,5 do
            local a,b,c,d,e = string.byte(src,i,i+4)
            local j = (i-1)/5*4
            data[j+1],data[j+2],data[j+3],data[j+4] = (a-40)*64+b-40,c-40,d-40,e-40
        end
        row[3] = data
    end
    for i = 1, #data, 4 do
        p:rect(x+data[i]*scale,y+data[i+1]*sy,data[i+2]*scale,data[i+3]*sy,opts)
    end
end

local home = require("thai_home")
local status = require("thai_status")

function T.enabled()
    return enabled
end

local function resolve(label)
    if not enabled or type(label) ~= "string" or label == "" then return nil end
    local row = lookup(label)
    if row then return {label} end
    -- Tablet rule tiles prepend the active goal to a translated summary.
    if label:find(": ", 1, true) then
        for _, prefix in ipairs({"In use now: ", "Your goal: ", "Also in use: "}) do
            if label:sub(1, #prefix) == prefix then
                local summary = label:sub(#prefix + 1)
                if lookup(summary) then return {prefix, summary} end
            end
        end
    end
    return home(label) or status(label)
end

function T.has(label)
    return resolve(label) ~= nil
end

-- Combine pre-rendered Thai labels with native numbers, item and area names.
function T.draw(p,x,y,label,opts,width)
    opts = opts or {}
    label = tostring(label or "")
    width = width or p:size()
    if width <= 0 then return end
    local parts = resolve(label)
    if not parts then return p:text(x,y,D.fit(p,label,width,opts),opts) end
    local size = opts.size or 14
    local sy = size >= 13 and math.min(1.15,size/13) or 0.88
    local native = table.clone(opts)
    native.align = "left"
    local runs,total = {},0
    for _,part in ipairs(parts) do
        local raw = type(part)=="table"
        local text = tostring(raw and part.raw or part)
        if text ~= "" then
            local row = not raw and lookup(text)
            local w = row and row[1]*sy or p:measure(text,native)
            runs[#runs+1] = {row=row,text=text,w=w}
            total += w+4
        end
    end
    total = math.max(1,total-4)
    local sx = math.min(1,width/total)
    if opts.align=="right" then x -= total*sx
    elseif opts.align=="center" then x -= total*sx/2 end
    local top = math.floor(y+(size-20*sy)/2+0.5)
    for _,r in ipairs(runs) do
        local w = r.w*sx
        if r.row then
            paint(p,r.row,x,top,w,opts.color,sy)
        else
            p:text(x,y+1,sx<1 and D.fit(p,r.text,w,native) or r.text,native)
        end
        x += w+4*sx
    end
end

local function line(row, color)
    ui.canvas(nil, 23, function(p)
        paint(p,row,0,0,p:size(),color)
    end)
end

function T.card(label, body, ...)
    if not T.has(label) then return ui.card(label,body,...) end
    return ui.card("",function()
        T.text(label,{color=core.ui.theme().accent})
        body()
    end,...)
end

function T.field(label,body,opts)
    local row = lookup(label)
    if not row then return ui.field(label,body,opts) end
    local w = math.floor(math.min(opts.label_width or 280,(ui.width() or 0)*0.45))-10
    if w < 48 or row[1] > w*1.8 then return ui.field(label,body,opts) end
    local x,y = im.get_cursor_pos()
    local detail = lookup(opts.detail)
    local options = table.clone(opts)
    if detail and detail[1] <= w*1.8 then options.detail = " " else detail = nil end
    local theme = core.ui.theme()
    ui.canvas(w,detail and 40 or 23,function(p)
        paint(p,row,0,opts.detail and 1 or 11,w,theme.text)
        if detail then paint(p,detail,0,22,w,theme.muted,0.9) end
    end)
    im.set_cursor_pos(x,y)
    return ui.field(" ",body,options)
end

function T.section(label,...)
    local row = lookup(label)
    if not row then return ui.section(label,...) end
    line(row,core.ui.theme().accent)
end

function T.text(label,opts)
    local row = lookup(label)
    if not T.has(label) then return ui.text(label,opts) end
    local theme = core.ui.theme()
    local color = opts and (opts.color or opts.muted and theme.muted) or theme.text
    if row and row[1] <= (ui.width() or 0) then return line(row,color) end
    ui.canvas(nil,23,function(p)
        T.draw(p,0,2,label,{size=13,color=color},p:size())
    end)
end

function T.kv(label,value,opts)
    local row = lookup(label)
    if not row then return ui.kv(label,value,opts) end
    local theme = core.ui.theme()
    return ui.canvas(nil,23,function(p)
        local width = p:size()
        local left = math.min(row[1],width*0.44)
        paint(p,row,0,0,left,theme.muted)
        local style = {align="right",size=13,color=opts and opts.color or theme.text,font=opts and opts.mono and "mono" or "regular"}
        if label=="Map" or label=="Name" or label=="Base" then
            p:text(width,2,D.fit(p,tostring(value),width-left-8,style),style)
        else
            T.draw(p,width,2,value,style,width-left-8)
        end
    end)
end

-- Require both labels and preserve original option indices.
function T.segmented(id,options,index,...)
    if not enabled or #options ~= 2 or id == "pilot_ui_language" then
        return ui.segmented(id,options,index,...)
    end
    local rows, counts = {}, {}
    local width = 0
    for i=1,2 do
        if type(options[i]) ~= "string" then return ui.segmented(id,options,index,...) end
        local label,count = options[i]:match("^(.-) (%(%d+%))$")
        rows[i] = lookup(label or options[i])
        if not rows[i] then return ui.segmented(id,options,index,...) end
        counts[i] = count
        width = math.max(width,rows[i][1]+(count and 44 or 0)+20)
    end
    width = math.min(width,math.floor(ui.width()/2))
    if width < 44 then return ui.segmented(id,options,index,...) end
    local theme = core.ui.theme()
    local picked = index
    ui.canvas(width*2,32,function(p)
        for i=1,2 do
            local x = (i-1)*width
            local over,hit = p:hit(x,0,width-2,32)
            local ink = i==index and theme.accent or over and theme.text or theme.text2
            p:rect(x,0,width-2,32,{color=theme.raised,rounding=6})
            if i==index then p:rect(x+6,30,width-14,2,{color=ink}) end
            paint(p,rows[i],x+7,3,width-(counts[i] and 50 or 14),ink)
            if counts[i] then p:text(x+width-8,8,counts[i],{align="right",color=ink,size=12}) end
            if hit then picked=i end
        end
    end)
    return picked~=index,picked
end
-- Only replace short, fully translated choice lists. Preserve indices, values
-- and the native searchable dropdown for long lists and game-provided data.
function T.dropdown(id,items,index,opts)
    if not enabled or #items < 2 or #items > 8 or (opts and opts.search) then
        return ui.dropdown(id,items,index,opts)
    end
    local rows = {}
    local widest = 0
    for i,label in ipairs(items) do
        rows[i] = lookup(label)
        if not rows[i] then return ui.dropdown(id,items,index,opts) end
        widest = math.max(widest,rows[i][1])
    end
    if not rows[index] then return ui.dropdown(id,items,index,opts) end
    local theme = core.ui.theme()
    local width = math.min(opts and opts.width or 260,ui.width() or 260)
    if width < 78 then return ui.dropdown(id,items,index,opts) end
    local popup = "th_options##"..id
    local open = false
    ui.canvas(width,30,function(p)
        local over,hit = p:hit(0,0,width,30)
        open = hit
        p:rect(0,0,width,30,{color=theme.raised,border=over and theme.accent or D.faded(theme.muted,70),rounding=7,border_width=1})
        paint(p,rows[index],8,3,width-32,theme.text)
        p:icon(width-22,8,"chevron-down",{size=14,color=theme.muted})
    end)
    if open then im.open_popup(popup) end
    local picked = index
    if im.begin_popup(popup) then
        for i,row in ipairs(rows) do
            local x,y = im.get_cursor_pos()
            ui.canvas(widest+16,24,function(p)
                paint(p,row,6,0,widest,i==index and theme.accent or theme.text)
            end)
            im.set_cursor_pos(x,y)
            if im.selectable("##"..id..i,i==index,{w=widest+20,h=27}) then picked=i end
        end
        im.end_popup()
    end
    return picked~=index,picked
end

function T.button(label,opts)
    local row = lookup(label)
    if not row then return ui.button(label,opts) end
    opts = opts or {}
    local theme = core.ui.theme()
    local x = opts.icon and 32 or 10
    local width = math.min(row[1]+x+12,ui.width() or 260)
    if width < x+18 then return ui.button(label,opts) end
    local clicked = false
    ui.canvas(width,30,function(p)
        local over,hit = p:hit(0,0,width,30)
        clicked = hit
        local color = opts.kind=="danger" and theme.error or opts.kind=="primary" and theme.accent or theme.text
        p:rect(0,0,width,30,{color=D.faded(color,over and 40 or 15),rounding=7,border=D.faded(color,over and 140 or 50),border_width=1})
        if opts.icon then p:icon(9,7,opts.icon,{size=16,color=color}) end
        paint(p,row,x,3,width-x-8,color)
    end)
    return clicked
end
return T
