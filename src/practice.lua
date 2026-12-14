-- Unranked timing exercise. Uses the main game world and collision code.
Practice = {}
local game
local pd,gfx=playdate,playdate.graphics
local B,W=gfx.kColorBlack,gfx.kColorWhite
local mono,bold,large=Hud.FONT,gfx.font.new("fonts/Roobert-11-Bold"),gfx.font.new("fonts/Roobert-24-Medium")
local L,C,R=kTextAlignment.left,kTextAlignment.center,kTextAlignment.right
local function box(x,y,w,h,c)
    gfx.setColor(c or W)
    gfx.fillRect(x,y,w,h)
end
local function label(s,x,y,f,c,a)
    gfx.setFont(f or mono)
    gfx.setImageDrawMode(c==B and gfx.kDrawModeFillBlack or gfx.kDrawModeFillWhite)
    gfx.drawTextAligned(s,x,y,a or L)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
local stages={{0,0,15,"Slow",13},{0,48,20,"Steady",13},{100,48,25,"Quick",15},{160,42,30,"Live",17}}
local phase,stage,chain,tries="title",1,0,0
local tick,swap,ice,action,hp,success,points,delay,actionQueued
local function header(title,note)
    box(0,0,400,26)
    gfx.setColor(B)
    for i=0,2 do local x=9+i*8 gfx.fillPolygon(x,20,x+5,6,x+10,6,x+5,20) end
    label(title,40,3,bold,B)
    label(note,388,6,mono,B,R)
end
local function musician(i,x,y,scale)
    local img=Creatures.image(Bands.get("legends").members[i],3)
    local w,h=img:getSize()
    img:drawScaled(x-w*scale/2,y-h*scale,scale)
end
local function footer(left,right)
    box(12,202,376,1)
    box(12,210,145,24)
    label("Ⓐ "..left,85,211,bold,B,C)
    label(right,388,214,mono,W,R)
end
local title, card
local function drawTitle()
    if title then return end
    card = gfx.image.new(400,240,B)
    title=gfx.image.new(400,240,B)
    gfx.pushContext(title)
        header("BAND PRACTICE","CHOPPER DOWN")
        label("Return duet",13,35,large)
        label("JUNGLE  +  SNOW",15,74)
        box(284,33,104,62)
        musician(1,312,90,1.5)
        musician(3,360,90,1.5)
        box(13,105,374,1)
        for i,cmd in ipairs({"B  THROW","UP  SWAP","B  FREEZE"}) do
            local x=74+(i-1)*125
            if i<3 then label(">",x+62,127,mono,W,C) end
            if i==2 then
                gfx.setColor(W)
                gfx.fillRect(x-4,127,8,18)
                gfx.fillTriangle(x-15,130,x,116,x+15,130)
            else
                local im=gunIcon(i==1 and GUN_TYPE.BOOMERANG or GUN_TYPE.FROST)
                local w,h=im:getSize()
                gfx.setImageDrawMode(gfx.kDrawModeInverted)
                im:drawScaled(x-w,131-h,2)
                gfx.setImageDrawMode(gfx.kDrawModeCopy)
            end
            label(cmd,x,155,mono,W,C)
        end
        label("Freeze it before the boomerang returns.",200,179,mono,W,C)
        footer("Start","DOWN  Exit  /  Unranked")
    gfx.popContext()
end

local last, cursor, waitRelease, reviewing
function Practice.start(g)
    drawTitle()
    game = g
    waitRelease = pd.buttonIsPressed(pd.kButtonA)
    game.gameOverScreen:dismiss()
    game.training, game.pendingMode = true, nil
    game.modeMenu:setValue("practice")
    Music.stop()
    stage,chain,tries,phase = 1,0,0,"title"
    cursor,last = 0,nil
    pd.display.setRefreshRate(30)
    gfx.setDrawOffset(0,0)
end

function Practice.exit(g, mode)
    g.training = nil
    g.mode = mode or g.mode
    g.modeMenu:setValue(g.mode)
    pd.display.setRefreshRate(30)
    g:newGame()
    game = nil
end

local note = Music.cue
local function step()
    game:update()
    gfx.sprite.update()
    pd.frameTimer.updateTimers()
    pd.timer.updateTimers()
end

function Practice.trigger(self)
    if action=="swap" then
        self.inventory.currentIdx=self.inventory:findGun("FROST")
        self:equipCurrentGun()
    end
    self.gun:setTriggerHeld(action=="throw" or action=="freeze")
end
-- Run the drill at its teaching tempo without slowing display or input.
local tempo, pendingUp, pendingB
local function prepare()
    tempo, pendingUp, pendingB = 0, false, false
    phase="ready"
    actionQueued=false
    tick,swap,ice,action,hp,success,points,delay=0,false,false,nil,5000,false,0,nil
    game:newGame(1234)
    game.practice,game.moved,game.fired=true,true,true
    Music.stop()
    game.hud:setVisible(false)
    -- Ignore the A press that launched the exercise while we settle on the floor.
    game.player.handleInput=function() end
    for _=1,2 do step() end
    local h=game.helicopter
    h:stopFlying()
    h.phase,h.hoverLeft,h.facingLeft,h.gunTarget="hover",math.huge,false,nil
    h:showPose("fly")
    h:moveTo(game.player.position.x-HELICOPTER_WIDTH/2,0)
    h.gun:stopShooting()
    h.health=hp
    for _=1,3 do step() end
    h:moveBy(stages[stage][1],stages[stage][2])
    game.inventory:addGun("BOOMERANG")
    game.inventory:addGun("FROST")
    game.inventory.currentIdx=game.inventory:findGun("BOOMERANG")
    game:equipCurrentGun()
    for _=1,2 do step() end
    -- Keep the same distance and return window on every retry.
    game.player.step=function() end
    pd.display.setRefreshRate(30)
end
local function result()
    pd.display.setRefreshRate(30)
    phase="result"
    success=game.run.lastDuet ~= nil and points==105
    if success then last=game.run.lastDuet.timing end
    cursor = last and last[3] or 0
    reviewing = false
    Crank.update()
    chain=success and chain+1 or 0
    local finale=success and stage==#stages
    local msg=success and (finale and "Full set!" or "Return duet!") or (not swap and "Tap Up to swap" or (not ice and "Tap B again" or "Frost came late"))
    gfx.pushContext(card)
        gfx.clear(B)
        header("STAGE "..stage.." / 4","ATTEMPT "..tries)
        box(0,26,400,81)
        for i=1,11 do
            if finale or i<=(success and stage*2+1 or 2) then
                local x=finale and (19+(i-1)*36) or (200+(i-(success and stage+1 or 1.5))*36)
                musician(i,x,98-(i%3)*6,1.4)
            end
        end
        for x=6,396,9 do box(x,104,4,4,B) end
        label(msg,12,115,bold)
        label(points.." / 105",386,115,bold,W,R)
        label(success and "30 OUT    15 FROST    60 RETURN" or "Try B, Up, B in quick succession.",13,146)
        if last then label("UP Rewind",386,146,mono,W,R) end
        local timing=delay and ("Frost after "..delay.." ticks") or "Three separate presses"
        if delay and not success and delay>stages[stage][5] then
            local late = delay-stages[stage][5]
            timing = "Try "..late..(late==1 and " tick" or " ticks").." earlier"
        end
        label(timing,13,174)
        label("STREAK  "..chain,386,174,mono,W,R)
        footer(finale and "Again" or (success and "Next" or "Retry"),"L/R Stage    DOWN Exit")
    gfx.popContext()
    note(success and 1046 or 196)
    if success then Music.reply("jungle", "snow", "returnIce", last) end
end
local function strip()
    gfx.pushContext()
    gfx.setDrawOffset(0,0)
    box(0,218,400,22,B)
    box(0,218,400,1)
    label(stage.."/4",7,222)
    local nextStep=tick==0 and 1 or (not swap and 2 or (not ice and 3 or 4))
    for i,text in ipairs({"B Throw","UP Swap","B Freeze"}) do
        local x=49+(i-1)*86
        if i==nextStep then box(x,221,81,17) end
        label(text,x+40,222,mono,i==nextStep and B or W,C)
    end
    label(phase=="ready" and stages[stage][4] or tostring(points),390,222,mono,W,R)
    gfx.popContext()
end
local function replay()
    if not last then return end
    Crank.update()
    local before = cursor
    local change = Crank.change / 5
    if pd.buttonIsPressed(pd.kButtonUp) then change = -1 end
    if change ~= 0 then reviewing = true end
    if not reviewing then return end
    cursor = clamp(cursor + change, 0, last[3])
    box(0,26,400,81)
    label("LAST DUET   /   Crank or hold UP to rewind",12,30,mono,B)
    box(22,71,356,2,B)
    for i, name in ipairs({"Throw","Frost","Return"}) do
        local t = last[i]
        local x = 22 + 356*t/last[3]
        box(x-2,66,5,12,B)
        label(name, x, i==2 and 47 or 81, mono, B, i==1 and L or (i==3 and R or C))
        if (before > t and cursor <= t) or (before < t and cursor >= t) then note(({392,659,880})[i]) end
    end
    box(21+356*cursor/last[3],55,3,30,B)
    label(math.floor(cursor).."t",200,82,mono,B,C)
end

function Practice.update()
    if phase=="title" or phase=="result" then gfx.setDrawOffset(0,0) end
    if pd.buttonJustPressed(pd.kButtonDown) then Practice.exit(game) return end
    local pressed=pd.buttonJustPressed
    local a,b,up=pressed(pd.kButtonA),pressed(pd.kButtonB),pressed(pd.kButtonUp)
    local dir=pressed(pd.kButtonLeft) and -1 or (pressed(pd.kButtonRight) and 1 or 0)
    if phase=="title" then
        if waitRelease and not pd.buttonIsPressed(pd.kButtonA) then waitRelease = false end
        if waitRelease or not a then title:draw(0,0) return end
        prepare()
    elseif phase=="result" then
        if dir~=0 then
            stage=(stage-1+dir)%#stages+1
            chain=0
            prepare()
        elseif a then
            if success then stage=stage%#stages+1 end
            prepare()
        else
            card:draw(0,0)
            if last then replay() end
            return
        end
    elseif a then
        prepare()
    end
    action=nil
    if phase=="ready" and b then
        action,phase="throw","playing"
        note(392)
        tries+=1
    elseif phase=="playing" then
        tempo += stages[stage][3]
        pendingUp, pendingB = pendingUp or up, pendingB or b
        if tempo < 30 then return end
        tempo -= 30
        up,b = pendingUp,pendingB
        pendingUp,pendingB = false,false
        if actionQueued then
            ice,action,delay,actionQueued=true,"freeze",tick,false
        elseif up and not swap then
            actionQueued=b
            swap,action=true,"swap"
            note(494)
        elseif b and swap and not ice then
            ice,action,delay=true,"freeze",tick
            note(587)
        end
    end
    step()
    if phase=="playing" then
        tick+=1
        local delta=hp-game.helicopter.health
        if delta>0 then
            hp=game.helicopter.health
            points+=delta
            note(delta==60 and 880 or (delta==15 and 659 or 523))
        end
        if tick>=66 or points>=105 and tick>50 then result() end
    end
    if phase=="result" then gfx.setDrawOffset(0,0) card:draw(0,0) else strip() end
end
