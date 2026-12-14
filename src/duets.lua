-- Optional replies to real contacts. Effects belong to this life/throw,
-- and never add damage or award a catch by themselves.
Duets = {}
local gfx = playdate.graphics
local abs = math.abs
local function note(x,y,hollow)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillCircleAtPoint(x,y,5)
    gfx.setColor(gfx.kColorWhite)
    if hollow then gfx.drawCircleAtPoint(x,y,3) else gfx.fillCircleAtPoint(x,y,3) end
    gfx.drawLine(x+3,y,x+3,y-8)
    gfx.drawLine(x+3,y-8,x+6,y-6)
end

local noteImage
function Duets.chute(c,g)
    local p = g.player
    local eligible = c.drop and not c.drop.caught and not p.vehicle and g:aliveHelicopters()>0
    if eligible and not c.note then
        if not noteImage then
            noteImage = gfx.image.new(16,16,gfx.kColorClear)
            gfx.pushContext(noteImage)
            note(7,9,false)
            gfx.popContext()
        end
        local s = gfx.sprite.new(noteImage)
        s:setUpdatesEnabled(false)
        s:setZIndex(Z.CRATE+1)
        s:add()
        c.note = s
    end
    if c.note then
        c.note:setVisible(eligible or false)
        c.note:moveTo(c.x+c.width/2,c.y+c.height-36-RunClock.frame%16//2)
    end
    if c.towUntil and c.towUntil>=RunClock.frame and not p.vehicle then
        local x,y = c.x+c.width/2,c.y+c.height-15
        local dx = clamp(p.x-x,-4,4)
        if RunClock.frame%3==0 then BeatMark(x+3*dx,y,"dash",6,dx,-0.5) end
        return dx
    end
    return 0
end

function Duets.tow(arc,x,y)
    if arc.towed or Player.current.vehicle then return end
    for _,sprite in ipairs(gfx.sprite.querySpritesInRect(x-13,y-13,26,26)) do
        local c=sprite --[[@as Crate]]
        if c.tag=="crate" and not c.landed and not c.gone and not c.towUntil then
            c.towUntil,arc.towed=RunClock.frame+18,true
            BeatMark(x,y,"double",12)
            Mastery.earn("pickupLine",nil,arc.mark)
            return
        end
    end
end

-- A ripple rises to meet a shot, then collapses into a spring pad.
local function pad(id,x,armed)
    local p=Player.current
    if not p or p.vehicle or not Map.current then return end
    if p.springPad then
        if p.springPad.armed and not armed then return end
        p.springPad:remove()
    end
    local s=gfx.sprite.new() --[[@as any]]
    p.springPad=s
    s.id,s.age,s.armed,s.life=id,0,armed,armed and 110 or 75
    s:setSize(90,54)
    s:setZIndex(Z.PROJECTILE)
    s:moveTo(x,Map.current:groundY(x)-21)
    s.draw=function()
        local r=math.min(41,10+s.age)
        for w=3,1,-2 do
            gfx.setColor(w==3 and gfx.kColorBlack or gfx.kColorWhite)
            gfx.setLineWidth(w)
            gfx.drawEllipseInRect(45-r,38,r*2,9)
            if not s.armed then
                gfx.drawEllipseInRect(45-r,42-r,r*2,r)
            else
                gfx.drawLine(37,29,45,21)
                gfx.drawLine(45,21,53,29)
                gfx.drawLine(45,21,45,35)
                if id=="moonBounce" then gfx.drawCircleAtPoint(45,12,6) end
            end
        end
    end
    s.update=function()
        s.age+=1
        if p.vehicle or s.age>s.life or p.springPad~=s then
            if p.springPad==s then p.springPad=nil end
            s:remove()
        else
            if s.age<=42 then s:markDirty() end
            if s.life-s.age<12 then s:setVisible(s.age%4<2) end
        end
    end
    s:add()
    Music.cue(armed and 784 or 392)
end

function Duets.bank(x)
    pad("skipBeat",x,false)
end

function Duets.center(x,y,x1,y1)
    local s=Player.current and Player.current.springPad
    if not s or s.armed then return end
    local dx,dy=s.x-x,s.y-y
    local u,v=x1-x,y1-y
    local r=math.min(41,10+s.age)
    -- The central pellet must cross the visible rising hoop.
    local half=r/2+5
    dx,dy=dx/r,(dy+15-r/2)/half
    u,v=u/r,v/half
    local d=clamp((dx*u+dy*v)/(u*u+v*v),0,1)
    if (dx-u*d)^2 + (dy-v*d)^2 <= 1 then
        s.armed,s.life=true,s.age+90
        s:markDirty()
        Music.cue(784)
    end
end

function Duets.splash(h)
    if not h or not h.rising or h.rebounded or (h.tractorDrop or 0)<=0 then return end
    local x=h:centerX()
    if Map.current:groundY(x)-h.y-h.height*0.75<=68 then
        h.rebounded=true
        pad("moonBounce",x,true)
    end
end

function Duets.jump(p)
    local s=p.springPad
    if not s or not s.armed or abs(p.x-s.x)>41 or abs(p.y-s.y-21)>22 then return end
    s:remove()
    p.springPad=nil
    p.spring=7
    BeatMark(s.x,s.y+16,"ring",14)
    Mastery.earn(s.id)
end

function Duets.knot(t)
    local p=Player.current
    if not p or p.vehicle or p.tether~=t then
        if p and p.tether==t then p.tether=nil end
        if t.knot then t.knot:remove() end
        return
    end
    if not t.live and RunClock.frame-t.hookTick>18 then
        if t.knot then t.knot:setVisible(false) end
        return
    end
    if not t.knot then
        local s=gfx.sprite.new()
        s:setZIndex(Z.PROJECTILE+2)
        s:setSize(16,16)
        s.draw=function() note(7,9,not t.live) end
        s:add()
        t.knot=s
    end
    local f=RunClock.frame-(t.live or t.hookTick)
    local a=math.min(1,f/(t.live and 8 or 20))
    t.knot:moveTo(t.x+(p.x-t.x)*a,t.y+(p.y-12-t.y)*a)
    t.knot:setVisible(f<=18 and not t.spent)
    if f==5 then Music.cue(t.live and 988 or 494) end
end

function Duets.bolt()
    local t=Player.current and Player.current.tether
    if t and t.hookTick and not t.live and not Player.current.vehicle then
        local f=RunClock.frame-t.hookTick
        if f>=4 and f<=18 then
            t.live=RunClock.frame
            Music.cue(659)
        end
    end
end

function Duets.reverse(p,left)
    local t=p.tether
    if not t or not t.live or t.spent or p.vehicle then return end
    local f=RunClock.frame-t.live
    if f>=6 and f<=18 then
        t.spent,p.dashLeft,p.vx=true,5,left and -240 or 240
        BeatMark(p.x,p.y-10,"dash",10)
        Mastery.earn("liveWire")
    end
end
