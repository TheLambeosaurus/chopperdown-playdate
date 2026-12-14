-- The crank, read once per frame and shared. playdate.getCrankChange()
-- returns the change since the *last call*, so if two things called it each
-- would only see part of the movement. Game calls Crank.update() at the
-- start of every frame; everything else reads the fields.
--
-- Tests can set Crank.override = {docked = false, position = 90, change = 30}.

Crank = {
    docked = true,
    position = 0,     -- degrees, 0 = pointing up, clockwise
    change = 0,       -- degrees turned this frame (+ clockwise)
    override = nil,
}

function Crank.update()
    local o = Crank.override
    if o then
        Crank.docked, Crank.position, Crank.change = o.docked, o.position or 0, o.change or 0
        return
    end
    Crank.docked = playdate.isCrankDocked() or (Debug and Debug.crankDocked) or false
    Crank.position = playdate.getCrankPosition()
    local change = playdate.getCrankChange()   -- always read, so it doesn't pile up
    Crank.change = Crank.docked and 0 or change
end

-- Crank angle -> screen aim angle: crank up = aim up, crank forward (the
-- way it naturally turns from up) = aim right, crank down = aim down.
function Crank.aimAngle()
    return (Crank.position - 90) % 360
end

-- Interact with one object per turn. Use the same focus for prompts even
-- when docked. Only nearby interactable objects need checking.
function Crank.reset()
    Crank.objects, Crank.focus = {}, nil
end

function Crank.watch(object)
    table.insert(Crank.objects, object)
end

function Crank.forget(object)
    for i, obj in ipairs(Crank.objects) do
        if obj == object then table.remove(Crank.objects, i) break end
    end
    if Crank.focus == object then Crank.focus = nil end
end

function Crank.choose(player)
    if player.vehicle then Crank.focus = player.vehicle return end
    local nearest, distance
    for _, obj in ipairs(Crank.objects) do
        local dx, dy = math.abs(player.x - obj.x), math.abs(player.y - obj.y)
        if (not distance or dx + dy < distance) and
            ((obj.isWreck and dx < 40 and dy < 30)
             or (obj.tag == "siren" and not obj.falling and dx < 45 and dy < 40)
             or (obj.tag == "ridejeep" and obj.state == "parked" and obj:touchingPlayer())) then
            nearest, distance = obj, dx + dy
        end
    end
    if nearest then
        Crank.focus = nearest
    elseif playdate.buttonIsPressed(playdate.kButtonDown) then
        if player.onGround and Crank.change < 0 and Settings.on("dig") then
            Crank.focus = "dig"
        else
            Crank.focus = Settings.on("crateSteer") and "chutes" or nil
        end
    else
        Crank.focus = "spin"
    end
end
Crank.reset()
