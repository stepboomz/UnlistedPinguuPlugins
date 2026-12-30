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

local function paint(p, row, x, y, width, color)
    local opts = {color=color}
    local scale = math.min(1, width / row[1])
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
        p:rect(x+data[i]*scale,y+data[i+1],data[i+2]*scale,data[i+3],opts)
    end
end

function T.draw(p, x, y, label, opts, width)
    local row = lookup(label)
    if not row or width <= 0 or row[1] > width*1.35 then return p:text(x,y,D.fit(p,label,width,opts),opts) end
    paint(p,row,x,y,width,opts.color)
end

local function line(row, color)
    ui.canvas(nil, 23, function(p)
        paint(p,row,0,0,p:size(),color)
    end)
end

function T.card(label, body, ...)
    local row = lookup(label)
    if not row then return ui.card(label,body,...) end
    return ui.card("",function()
        line(row,core.ui.theme().accent)
        body()
    end,...)
end

function T.field(label,body,opts)
    local row = lookup(label)
    if not row then return ui.field(label,body,opts) end
    local w = math.floor(math.min(opts.label_width or 280,(ui.width() or 0)*0.45))-10
    if w < 60 or row[1] > w*1.35 then return ui.field(label,body,opts) end
    local x,y = im.get_cursor_pos()
    local detail = lookup(opts.detail)
    local options = table.clone(opts)
    if detail and detail[1] <= w*1.35 then options.detail = " " else detail = nil end
    local ok, err = ui.field(" ",body,options)
    local nx,ny = im.get_cursor_pos()
    local theme = core.ui.theme()
    im.set_cursor_pos(x,y)
    ui.canvas(w,detail and 40 or 23,function(p)
        paint(p,row,0,opts.detail and 1 or 11,w,theme.text)
        if detail then paint(p,detail,0,21,w,theme.muted) end
    end)
    im.set_cursor_pos(nx,ny)
    return ok,err
end

function T.section(label,...)
    local row = lookup(label)
    if not row then return ui.section(label,...) end
    line(row,core.ui.theme().accent)
end

function T.text(label,opts)
    local row = lookup(label)
    if not row or row[1] > (ui.width() or 0)*1.25 then return ui.text(label,opts) end
    local theme = core.ui.theme()
    line(row,opts and (opts.color or opts.muted and theme.muted) or theme.text)
end

function T.kv(label,value,opts)
    local row = lookup(label)
    local w = ui.width()
    if not row or not w or w < row[1]+30+8*#tostring(value) then return ui.kv(label,value,opts) end
    local x,y = im.get_cursor_pos()
    local ok,err = ui.kv(" ",value,opts)
    local nx,ny = im.get_cursor_pos()
    im.set_cursor_pos(x,y)
    ui.canvas(row[1]+2,22,function(p) paint(p,row,0,0,row[1],core.ui.theme().muted) end)
    im.set_cursor_pos(nx,ny)
    return ok,err
end

-- Only these fixed pairs are localizable. Leave game values and arbitrary option lists intact.
function T.segmented(id,options,index,...)
    if not enabled or (id ~= "loot_view" and id ~= "for##spec_list" and id ~= "take") or #options ~= 2 then
        return ui.segmented(id,options,index,...)
    end
    local rows, counts = {}, {}
    local width = 0
    for i=1,2 do
        local label,count = options[i]:match("^(.-) (%(%d+%))$")
        rows[i] = lookup(label or options[i])
        if not rows[i] then return ui.segmented(id,options,index,...) end
        counts[i] = count
        width = math.max(width,rows[i][1]+(count and 44 or 0)+20)
    end
    width = math.min(width,math.floor(ui.width()/2))
    if width < 74 then return ui.segmented(id,options,index,...) end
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
return T
