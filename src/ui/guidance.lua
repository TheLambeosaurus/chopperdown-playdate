-- One contextual instruction, a target bracket and a landing mark.
-- Reuse their small images so moving a marker never repaints the whole sky.
local gfx <const> = playdate.graphics
local font <const> = gfx.font.new("fonts/Roobert-9-Mono-Condensed")
local bold <const> = gfx.font.new("fonts/Roobert-11-Bold")
local center <const> = kTextAlignment.center
local tips = {
    snow = "Ice slides  /  Turn early to brake",
    reef = "Tap A to swim  /  Break the three parts",
    embers = "Ride the rising embers over lava",
    swamp = "Shoot gas bubbles from a distance",
    sky = "Wind pushes you  /  Land on clouds",
    moon = "Low gravity  /  Down to dive",
}
---@class GuideMarker: _Sprite
---@field shown boolean
local function marker(w, h, draw)
    local image = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(image)
    draw()
    gfx.popContext()
    local sprite = gfx.sprite.new(image) --[[@as GuideMarker]]
    sprite:setZIndex(Z.HUD - 1)
    sprite:setVisible(false)
    sprite.shown = false
    sprite:setUpdatesEnabled(false)
    sprite:add()
    return sprite
end

-- Only cross the Lua / sprite boundary when a marker changes state.
local function visibleMarker(sprite, show)
    if sprite.shown == show then return end
    sprite.shown = show
    sprite:setVisible(show)
end

class("Guidance").extends()
function Guidance:init()
    self.gold, self.goldLabel, self.pickup = nil, nil, nil
    self.iceArrow = marker(15,15,function()
        for width=4,2,-2 do
            gfx.setColor(width==4 and gfx.kColorBlack or gfx.kColorWhite)
            gfx.setLineWidth(width)
            gfx.drawLine(11,2,4,7)
            gfx.drawLine(4,7,11,12)
        end
    end)
    self.answer = marker(22,22,function() end)
    self.answer:setIgnoresDrawOffset(true)
    self.timer, self.lockLeft = 0, 0
    self.bandNews, self.lowPass = nil, 0
    self.tray = marker(310, 74, function() end)
    self.tray:setIgnoresDrawOffset(true)
    self.tray:setZIndex(Z.HUD)
    self.dash = marker(29,13,function()
        for w=4,2,-2 do
            gfx.setColor(w==4 and gfx.kColorBlack or gfx.kColorWhite)
            gfx.setLineWidth(w)
            gfx.drawLine(3,6,25,6)
            for _,y in ipairs({2,10}) do
                gfx.drawLine(8,y,3,6)
                gfx.drawLine(20,y,25,6)
            end
        end
    end)
    self.diamond = marker(17,17,function()
        for w=4,2,-2 do
            gfx.setColor(w==4 and gfx.kColorBlack or gfx.kColorWhite)
            gfx.setLineWidth(w)
            for _,dx in ipairs({-6,6}) do
                gfx.drawLine(8,2,8+dx,8)
                gfx.drawLine(8+dx,8,8,14)
            end
        end
    end)
    self.stripe = marker(40,6,function()
        gfx.setColor(gfx.kColorBlack)
        gfx.fillRect(0,0,40,6)
        gfx.setColor(gfx.kColorWhite)
        for x=1,36,5 do gfx.drawLine(x,4,x+3,1) end
    end)
    self.swing = marker(104,34,function()
        for i=-5,5 do
            local x,y=52+i*9,4+i*i
            gfx.setColor(gfx.kColorBlack)
            gfx.fillCircleAtPoint(x,y,3)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillCircleAtPoint(x,y,2)
        end
    end)
    self.halo = marker(34, 42, function()
        gfx.setColor(gfx.kColorWhite)
        gfx.setDitherPattern(0.4, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(0,0,34,42)
    end)
    self.halo:setZIndex(Z.HELICOPTER - 1)
    self.beacon = marker(19,19,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(9,9,9)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(9,9,8)
        gfx.drawArc(9,9,5,20,300)
        gfx.drawLine(9,9,14,5)
        gfx.fillCircleAtPoint(14,5,2)
    end)
    self.flag = marker(26,18,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillPolygon(0,0,26,6,0,14)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillPolygon(2,2,22,6,2,11)
        gfx.drawLine(1,1,1,17)
    end)
    self.danger = marker(26,22,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillTriangle(0,11,25,0,25,22)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillTriangle(3,11,24,2,24,20)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(17,6,3,7)
        gfx.fillRect(17,14,3,2)
    end)
    self.danger:setIgnoresDrawOffset(true)
    self.danger:setZIndex(Z.HUD_OVERLAY)
    self.drop = marker(44,8,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(0,0,44,8)
        gfx.setColor(gfx.kColorBlack)
        for x=5,38,5 do gfx.drawLine(x,6,x+4,1) end
    end)
    self.crater = marker(51,15,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRoundRect(0,0,51,15,5)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawRoundRect(1,1,49,13,5)
        gfx.setLineWidth(2)
        for x=6,40,5 do if x<16 or x>30 then gfx.drawLine(x,10,x+4,4) end end
        gfx.drawLine(21,4,29,11)
        gfx.drawLine(21,11,29,4)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(24,2,3,11)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillTriangle(20,0,30,0,25,5)
    end)
    self.ready = marker(34,12,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillTriangle(0,0,7,6,0,12)
        gfx.fillTriangle(34,0,27,6,34,12)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillTriangle(1,2,6,6,1,10)
        gfx.fillTriangle(33,2,28,6,33,10)
    end)
    self.notch = marker(12,6,function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(0,0,12,6)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillRect(1,1,10,4)
    end)
    self.firstRide, self.rideHint = nil, 0
    self.label = marker(320, 18, function() end)
    self.label:setIgnoresDrawOffset(true)
    -- The lock bracket can cross the opening button hint as a craft enters.
    self.label:setZIndex(Z.HUD_OVERLAY - 1)
    self.lock = marker(24, 18, function()
        for _, x in ipairs({1, 22}) do
            local dx = x == 1 and 4 or -4
            for line = 3, 1, -2 do
                gfx.setLineWidth(line)
                gfx.setColor(line == 3 and gfx.kColorWhite or gfx.kColorBlack)
                gfx.drawLine(x, 2, x, 15)
                gfx.drawLine(x, 2, x + dx, 2)
                gfx.drawLine(x, 15, x + dx, 15)
            end
        end
    end)
    self.wind = marker(21, 11, function()
        for width = 5, 2, -3 do
            gfx.setLineWidth(width)
            gfx.setColor(width == 5 and gfx.kColorWhite or gfx.kColorBlack)
            gfx.drawLine(3, 5, 17, 5)
            gfx.drawLine(13, 2, 17, 5)
            gfx.drawLine(13, 8, 17, 5)
        end
    end)
    self.shadow = marker(21, 6, function()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(0, 0, 21, 6)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(2, 1, 17, 4)
    end)
end

function Guidance:visit(game)
    self.tip = not game.visited[game.levelName] and tips[game.levelName] or nil
    game.visited[game.levelName] = true
end

function Guidance:notice(message, frames)
    self.message, self.timer, self.skill = message, frames, false
end

function Guidance:show(text, y)
    if text ~= self.text then
        self.text = text
        visibleMarker(self.label, text ~= nil)
        if text then
            local img = self.label:getImage()
            img:clear(gfx.kColorClear)
            gfx.pushContext(img)
            local w = font:getTextWidth(text) + 16
            gfx.setColor(gfx.kColorWhite)
            gfx.fillRoundRect(159 - w / 2, 0, w + 2, 18, 4)
            gfx.setColor(gfx.kColorBlack)
            gfx.fillRoundRect(160 - w / 2, 1, w, 16, 3)
            gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
            gfx.setFont(font)
            gfx.drawTextAligned(text, 160, 2, center)
            gfx.popContext()
            self.label:markDirty()
        end
    end
    if text and self.label.y ~= y then self.label:moveTo(200, y) end
end

function Guidance:prompt(g)
    local p, focus = g.player, Crank.focus
    if g.selector then return end
    if g.show and g.show.running and self.timer>0 then return self.message end
    if g.arrangement==2 and not p.vehicle then
        local gun=g.gun.gun
        local _,rail=g.inventory:findGun("RAIL")
        local nextGun=g.inventory.guns[g:swapIndex()]
        if not rail or gun.maxAmmo and gun.ammo<(gun.ammoPerShot or 1) then
            return "UP   "..nextGun.label.."   /   "..(rail and "Recharging" or "Rail empty")
        end
        if p.dashUntil>=RunClock.frame then return "Turn to dash" end
        local boss=g.helicopter
        if boss and boss.kind=="boss" and boss:iceTarget() then
            if gun.name=="RAIL" then return "B   Rail the ice pip" end
            return nextGun.name=="RAIL" and "UP   Rail the ice pip" or "Hold UP   Select Rail"
        end
    end
    if p.springPad and p.springPad.armed then return "A   Jump on the ring" end
    if p.tether and p.tether.live and not p.tether.spent then return "Reverse on the returning note" end
    if (g.run.splitUntil or -1) >= RunClock.frame then return g.run.delta end
    local reply = Mastery.replyReady(g)
    if reply and g.gun.gun.name=="BOOMERANG" then return "B   Mark the return for a tow" end
    if reply and g.gun.gun.name=="SHOTGUN" then return "B   Starburst for Rimshot" end
    if reply and g.inventory.guns[g:swapIndex()].name=="SHOTGUN" then return "UP   Shotgun for Rimshot" end
    if reply and not (g.priorCards and g.priorCards.backbeat) and not (g.run.cards and g.run.cards.backbeat) then
        if g.gun.gun.name == "MACHINE_GUN" then return "B   Finish Backbeat" end
        if g.inventory.guns[g:swapIndex()].name == "MACHINE_GUN" then return "Tap UP then B   Backbeat reply" end
    end
    if g.quickLeft > 0 and not p.vehicle and self.timer == 0 then return self.pickup end
    if (p.steamUntil or -1) >= RunClock.frame then return "A   Catch the steam" end
    local wake = g.map.wake
    if wake and wake.floe and wake.expires>=RunClock.frame then return "Tap A in the rising ring" end
    if wake and wake.count<3 and wake.expires>=RunClock.frame then return "Swim through rings   "..wake.count.."/3" end
    if self.timer > 0 then return self.message end
    if not p.vehicle and type(focus) == "table" then
        if focus.isWreck then return "Crank fast to fly" end
        if focus.tag == "ridejeep" then return "Crank to drive" end
        if focus.tag == "siren" then return "Crank to call air strike" end
    end
    if self.bandNews and not self.danger.shown then
        self:notice(self.bandNews,60)
        self.bandNews = nil
        return self.message
    end
    if self.danger.shown then return end
    if not g.session and not g.training and g.waveAge>=145 and g.waveAge<213 then
        local request=Mastery.request()
        if request then return "Request   /   "..request.title end
    end
    if self.tip and g.waveAge >= 40 and g.waveAge <= 125 then return self.tip end
    if g.director.wave == 1 and g.waveAge < 130 and not (g.moved and g.fired) then
        return "Hold B  /  Dodge left or right"
    end
    if self.firstRide and self.rideHint < 75 and not p.vehicle then
        self.rideHint += 1
        if not self.firstRide.expired then
            return self.firstRide.x > p.x and "Crank at sparks to fly  >>" or "<<  Crank at sparks to fly"
        end
    end
    if self.gold and not self.gold.gone and g.waveAge > 60 then
        local dx = self.gold.x - g.cameraX
        if dx > 370 then return self.goldLabel .. "  >>" end
        if dx < -10 then return "<<  " .. self.goldLabel end
        if g.waveAge < 125 then return self.goldLabel end
    end
    if g.map.wind and g.map.wind:gusting() then
        return g.map.wind.dir > 0 and "WIND  >>>" or "<<<  WIND"
    end
end

function Guidance:indicators(g)
    local p, focus = g.player, Crank.focus
    visibleMarker(self.iceArrow, false)
    local boss=g.helicopter
    if g.arrangement==2 and boss and boss.kind=="boss" then
        local ice=boss:iceTarget()
        if ice and boss:currentTarget()~=ice then
            local x,y=ice:center()
            local right=x>p.x
            visibleMarker(self.iceArrow, true)
            self.iceArrow:setImageFlip(right and gfx.kImageFlippedX or gfx.kImageUnflipped)
            self.iceArrow:moveTo(clamp(x+(right and -24 or 24),g.cameraX+10,g.cameraX+390),math.max(44,y))
        end
    end
    visibleMarker(self.swing, p.tether~=nil and not p.onGround and not p.vehicle and math.abs(p.vy)<110)
    if self.swing.shown then self.swing:moveTo(p.x,p.y+11) end
    visibleMarker(self.diamond, false)
    if g.gun.gun.fire=="rail" and p.arcs then
        local x,y=g.gun:muzzle()
        local a=math.rad(g.gun.angle)
        local cx,cy=MapWeapons.crossing(x,y,x+480*math.cos(a),y+480*math.sin(a))
        if cx and cy then self.diamond:moveTo(cx,cy) visibleMarker(self.diamond, true) end
    end
    visibleMarker(self.dash, not p.vehicle and p.dashUntil>=RunClock.frame)
    if self.dash.shown then self.dash:moveTo(p.x,p.y-3) end
    visibleMarker(self.halo, not p.vehicle)
    if not p.vehicle then self.halo:moveTo(p.x,p.y-16) end
    local wreck = type(focus) == "table" and focus.isWreck and focus or self.firstRide
    visibleMarker(self.beacon, wreck ~= nil and not wreck.expired and not p.vehicle)
    if self.beacon.shown then self.beacon:moveTo(wreck.x,wreck.y-32) end
    visibleMarker(self.flag, self.gold ~= nil and not self.gold.gone and (p.vehicle ~= nil or p.bailUntil ~= nil))
    if self.flag.shown then
        local x,y,w,h = self.gold:getBounds()
        self.flag:moveTo(x+w/2+12,y+h-26)
    end
    local danger, drop
    for _, h in ipairs(g.helicopters) do
        if (h.tractorLeft or 0) > 0 or h.rising and (h.tractorDrop or 0)>0 then drop = h end
        if h.openingPass and self.lowPass > 0 then danger = h
        elseif not danger and (h.phase=="strafe" or h.phase=="bomb" or h.phase=="aim") then
            local x = h:centerX() - g.cameraX
            if x < 0 and not h.facingLeft or x > 400 and h.facingLeft then danger = h end
        end
    end
    visibleMarker(self.danger, danger ~= nil)
    if danger then
        local right = danger:centerX() - g.cameraX > 200
        self.danger:setImageFlip(right and gfx.kImageFlippedX or gfx.kImageUnflipped)
        self.danger:moveTo(right and 385 or 15, clamp(danger.y+18,32,201))
    end
    self.lowPass = math.max(0,self.lowPass-1)
    local mark = Level.current.landingX
    visibleMarker(self.crater, mark ~= nil and g.gun.gun.fire == "beam")
    if self.crater.shown then self.crater:moveTo(mark,math.min(215,g.map:groundY(mark)-11)) end
    visibleMarker(self.stripe, false)
    visibleMarker(self.drop, drop ~= nil)
    if drop then
        local x = clamp(drop:centerX(),1,WORLD_MAX_X-1)
        local ground = g.map:groundY(x)
        if ground-drop.y-drop.height*0.75<=68 then
            self.stripe:moveTo(x,drop.y+drop.height+3)
            visibleMarker(self.stripe, true)
        end
        self.drop:moveTo(x,math.min(220,ground-3))
    end
    if not g.selector then self.trayKey = nil end
    visibleMarker(self.tray, g.selector ~= nil)
    if g.selector then
        self.tray:moveTo(200,p.y < 120 and 180 or (p.bossWave and 59 or 42))
        self:drawTray(g.inventory.guns, g.selector, g)
    end
end

function Guidance:drawTray(guns, selected, g)
    g = g or Debug.game
    local n = #guns
    local pin = g:pinnedIndex()
    local target = g.aimTarget
    local partner
    if target and g.inventory:findGun("STORM") then
        if (target.chilledLeft or 0) > 0 then partner = "FROST"
        elseif Damage.isBurning(target) then partner = target.burnMap == "swamp" and "MORTAR" or "FLAMER" end
        if not g.inventory:findGun(partner) then partner = nil end
    end
    local key = selected + n*20
    if pin ~= self.pin or g.pinAction ~= self.pinAction or partner ~= self.partner then self.trayKey = nil end
    self.pin, self.pinAction, self.partner = pin, g.pinAction, partner
    for _, gun in ipairs(guns) do key = key * 31 + math.floor(gun.ammo or 0) end
    if key == self.trayKey and guns[selected] == self.trayGun then return end
    self.trayGun = guns[selected]
    self.trayKey = key
    local image = self.tray:getImage()
    image:clear(gfx.kColorClear)
    gfx.pushContext(image)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRoundRect(0,0,310,74,7)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRoundRect(1,1,308,72,6)
    gfx.setFont(font)
    local count = math.min(n,5)
    local start = clamp(selected-2,1,n-count+1)
    for slot=1,count do
        local i = start + slot - 1
        local gun = guns[i]
        local x = 155 + (slot-(count+1)/2)*58
        local icon = gunIcon(gun)
        local w,h = icon:getSize()
        local scale = math.min(1.5,50/w,18/h)
        if i==selected then
            gfx.setColor(gfx.kColorWhite)
            gfx.fillRoundRect(x-28,17,56,36,4)
        end
        gfx.setImageDrawMode(i==selected and gfx.kDrawModeCopy or gfx.kDrawModeInverted)
        icon:drawScaled(x-w*scale/2,27-h*scale/2,scale)
        gfx.setImageDrawMode(i==selected and gfx.kDrawModeFillBlack or gfx.kDrawModeFillWhite)
        if pin == i or (pin and i == g.inventory.currentIdx) then gfx.drawText("=",x-26,34) end
        if partner and (gun.name == partner or gun.name == "STORM") then gfx.drawText("*",x+19,34) end
        gfx.drawTextAligned(gun.infinite and "inf" or tostring(math.floor(gun.ammo)),x,37,center)
    end
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText("< "..guns[selected].label:upper().." >",10,2)
    local action = g.pinAction or (pin == selected and "B Unpin" or "B Pin")
    if selected == g.inventory.currentIdx then action = "Cancel" end
    gfx.drawTextAligned(action.."  "..selected.."/"..n,300,2,kTextAlignment.right)
    local name = guns[selected].name
    local tip = Mastery.byId[name].tip
    for _, other in ipairs(guns) do
        if name=="FROST" and other.name=="BOOMERANG" then tip="Chill before the boomerang returns"
        elseif name=="STORM" and other.name=="FROST" then tip="Chain lightning into a chilled target"
        elseif name=="TRACTOR" and other.name=="FROST" then tip="Pull a chilled craft to ground" end
    end
    if name=="UZI" then tip="Both sides, then starter for Backbeat"
    elseif name=="RAIL" and g.inventory:findGun("FROST") then tip="Wait for ice, then Rail for Glass bell"
    elseif name=="BOOMERANG" and g.levelName=="snow" then tip=Mastery.byId.skate.tip
    elseif name=="BOOMERANG" and g.levelName=="swamp" and g.inventory:findGun("MORTAR") then tip=Mastery.byId.skip.tip
    elseif name=="FLAMER" and g.levelName=="embers" and g.inventory:findGun("FROST") then tip=Mastery.byId.steam.tip
    elseif name=="TORPEDO" and g.levelName=="reef" then tip=Mastery.byId.wake.tip
    elseif name=="TRACTOR" and g.levelName=="moon" then tip=Mastery.byId.lunar.tip end
    if name=="SHOTGUN" and g.inventory:findGun("UZI") then tip=Mastery.byId.rimshot.tip
    elseif name=="RAIL" and g.inventory:findGun("BOOMERANG") then tip=Mastery.byId.strings.tip
    elseif name=="SPEAR" and g.inventory:findGun("BOOMERANG") then tip=Mastery.byId.pendulum.tip
    elseif name=="TORPEDO" and g.inventory:findGun("FROST") then tip=Mastery.byId.floe.tip
    elseif name=="TRACTOR" and g.inventory:findGun("FROST") then tip=Mastery.byId.coldMoon.tip end
    if name=="BOOMERANG" and g.inventory:findGun("UZI") then tip=Mastery.byId.pickupLine.tip
    elseif name=="SHOTGUN" and g.inventory:findGun("GRENADE") then tip=Mastery.byId.skipBeat.tip
    elseif name=="STORM" and g.inventory:findGun("SPEAR") then tip=Mastery.byId.liveWire.tip
    elseif name=="RPG" and g.inventory:findGun("TRACTOR") then tip=Mastery.byId.moonBounce.tip end
    if partner then tip = "* "..GUN_TYPE[partner].label.." + Storm   /   Ready" end
    gfx.drawTextAligned(tip,155,55,center)
    gfx.popContext()
    self.tray:markDirty()
end

function Guidance:step(g)
    local p = g.player
    g.moved = g.moved or p.steering
    g.fired = g.fired or g.gun.triggerHeld
    if self.timer > 0 and not g.selector then self.timer -= 1 end
    self:indicators(g)
    local msg = self:prompt(g)
    local y = p.y < 115 and 204 or (p.bossWave and 32 or 13)
    if msg and ((msg == self.message and self.skill) or msg == g.run.delta or Mastery.replyReady(g)) then
        y = p.y > 185 and 145 or 206
    end
    if g.show and g.show.running and y<40 then y=35 end
    self:show(msg, y)
    local responding = msg ~= nil and msg == self.message and self.skill and g.band.answer ~= nil
    visibleMarker(self.answer, responding or false)
    if responding then
        local index = g.band.answer
        local name = Bands.get(g.band.key).members[index]
        local pose = 3 + (self.timer//6)%2
        if pose ~= self.pose or name ~= self.singer then
            self.pose,self.singer = pose,name
            local image = self.answer:getImage()
            gfx.pushContext(image)
            gfx.clear(gfx.kColorClear)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillRoundRect(0,0,22,22,4)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawRoundRect(1,1,20,20,3)
            local img=Creatures.image(name,pose)
            local w,h=img:getSize()
            local scale=math.min(18/w,18/h)
            img:drawScaled(11-w*scale/2,20-h*scale,scale)
            gfx.popContext()
            self.answer:markDirty()
        end
        self.answer:moveTo(180-font:getTextWidth(msg or "")//2,y)
    end
    if self.target ~= g.aimTarget then
        self.target, self.lockLeft = g.aimTarget, 14
    end
    -- The trajectory preview is cosmetic. Recheck an idle chain on alternate
    -- ticks, always resolving the exact path on shots and target changes.
    local reach, sparks, pierce
    local kind = g.gun.gun.fire
    if kind~="storm" and kind~="beam" and kind~="rail" and kind~="flame" then
        self.previewGun = nil
    elseif (kind=="storm" or g.busy and (kind=="beam" or kind=="rail"))
        and (not g.gun.triggerHeld or not g.gun:canFire()) and self.previewGun==g.gun
        and self.previewTarget==self.target and self.previewTick==RunClock.frame-1 then
        reach,sparks,pierce=self.previewReach,self.sparks,self.previewPierce
    else
        reach,sparks,pierce=MapWeapons.preview(g.gun,self.target)
        self.previewGun,self.previewTarget,self.previewTick,self.previewReach=g.gun,self.target,RunClock.frame,reach
        self.previewPierce=pierce
    end
    self.sparks = sparks
    local ready, notch = false, false
    -- The target was chosen just before guidance, ahead of sprite motion.
    local part = self.target and self.target.tag=="boss" and (g.aimPart or self.target:currentTarget())
    local warning = part and part.warn>0
    if self.target and (warning or self.lockLeft > 0 or reach ~= nil or g.gun.triggerHeld and g.gun.gun.mapWeapon) then
        local x, y
        if part then x, y = part:center() else x, y = self.target:aimPoint() end
        local visible = x >= g.cameraX and x <= g.cameraX + DISPLAY_WIDTH and y > 0
        visibleMarker(self.lock, visible)
        if visible then
            y = math.max(y, p.bossWave and 28 or 11)
            self.lock:moveTo(x,y)
            if reach then self.ready:moveTo(x,y) ready = true end
            if pierce or warning then self.notch:moveTo(x,y+11) notch = true end
            self.lockLeft = math.max(0, self.lockLeft - 1)
        end
    else
        visibleMarker(self.lock, false)
    end
    visibleMarker(self.ready, ready)
    visibleMarker(self.notch, notch)
    local landing = not p.onGround and not p.vehicle and (g.levelName == "moon" or g.levelName == "embers" or g.levelName == "sky")
    visibleMarker(self.shadow, landing)
    local gust = landing and g.map.wind and g.map.wind:gusting()
    visibleMarker(self.wind, gust or false)
    if landing then
        local x = clamp(p.x + p.vx * 0.15, 1, WORLD_MAX_X - 1)
        local y = g.map:groundY(x)
        if g.map.rescue and (y >= DISPLAY_HEIGHT or p.y > DISPLAY_HEIGHT) then x, y = g.map.rescue.safeX, g.map.rescue.safeY end
        self.shadow:moveTo(x, y - 3)
        if gust then
            self.wind:moveTo(x, y - 15)
            self.wind:setImageFlip(g.map.wind.dir > 0 and gfx.kImageUnflipped or gfx.kImageFlippedX)
        end
    end
end

function Guidance.confirm(mode)
    gfx.pushContext()
    gfx.setDrawOffset(0, 0)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRoundRect(34, 76, 332, 88, 8)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawRoundRect(37, 79, 326, 82, 6)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.setFont(bold)
    gfx.drawTextAligned("End run for " .. mode .. " mode?", 200, 92, center)
    gfx.drawTextAligned("Ⓐ Switch     Ⓑ Keep playing", 200, 126, center)
    gfx.popContext()
end

function Guidance.menu(g)
    local image = gfx.image.new(400, 240, gfx.kColorBlack)
    gfx.pushContext(image)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.setFont(bold)
    gfx.drawText("CHOPPER DOWN", 12, 12)
    gfx.setFont(font)
    local lines = g.timed and Soundcheck.help() or g.session=="encore" and {
        g.free and "FREE DRILLS" or g.show.pass and "PASS THE PLAYDATE" or "PLAY MY ENCORE",
        "B Play    UP Swap", "A Jump / Swim", Encore.item(g.lesson).title,
        g.free and "30s per move" or "10s per move",
        g.free and "Down+B restart" or "Match the beat",
        g.free and "A Next on clear" or "3 ticks for harmony",
        "Down exit on result", "Local only"
    } or g.session == "album" and {
        "POSTCARD REHEARSAL", "B Play    UP Swap", "30s per attempt",
        "Down exit on results", "Restart for menu", "Unranked"
    } or g.session == "remix" and {
        "REMIX   /   Unranked", "A Jump   B Play", "UP Swap", "Beat the wave 15 boss",
        "Pick after each map", "Air / Catch to jump", "Duet / Turn to dash"
    } or g.training and {
        "B  Throw", "Up  Swap", "B  Freeze", "A  Next or retry",
        "Left / Right  Stage", "Crank  Review timing", "Down  Exit practice", "Unranked"
    } or {
        "A  Jump / hold to fly", "B  Fire    Down  Duck", "Up  Swap / hold to pick",
        "Crank by wrecks to ride", "Down + reverse  Dig",
        "Up tray + B  Pin pair", "Tap A to swim in water",
        "DAILY " .. Records.code(g:today()), "W Wave  D Daily  P Test"
    }
    for i, line in ipairs(lines) do gfx.drawText(line, 12, 24 + 20 * i) end
    gfx.popContext()
    playdate.setMenuImage(image)
end
