local PINCER_CLOSE = 'hazard/qt-port/pincer-close'
local PINCER_OPEN = 'hazard/qt-port/pincer-open'
local DISTANCE = 500
local ENTER_TIME = 0.3
local pincers = {}   -- [note] = {attached = bool, startY = number, speed = number}

function onCreate()
    precacheImage(PINCER_CLOSE)
    precacheImage(PINCER_OPEN)
end

local function setPincerGraphic(name, open)
    loadGraphic(name, open and PINCER_OPEN or PINCER_CLOSE, 522, 293)
end

local function createPincer(note, y)
    local name = 'TermOutPincer'..note
    if luaSpriteExists(name) then removeLuaSprite(name, true) end

    makeLuaSprite(name, PINCER_OPEN, 0, 0)
    setObjectCamera(name, 'hud')
    setPincerGraphic(name, true)

    if not downscroll then
        setProperty(name..'.angle', 90)
        setProperty(name..'.offset.x', 220)
        setProperty(name..'.offset.y', 250)
    else
        setProperty(name..'.angle', 270)
        setProperty(name..'.offset.x', 195)
        setProperty(name..'.offset.y', -85)
    end

    setProperty(name..'.x', getPropertyFromGroup('strumLineNotes', note, 'x'))
    setProperty(name..'.y', y)
    addLuaSprite(name, true)
end

function onUpdate(elapsed)
    for note, data in pairs(pincers) do
        local name = 'TermOutPincer'..note
        setProperty(name..'.x', getPropertyFromGroup('strumLineNotes', note, 'x'))
        if data.attached then
            setProperty(name..'.y', getPropertyFromGroup('strumLineNotes', note, 'y'))
        end
    end
end

function onEvent(name, v1, v2)
    if name == 'TerminationOutro' then
        local note = tonumber(v1) or 0
        local speed = tonumber(v2) or 1.45

        if note < 0 then note = 0 end
        if note > 7 then note = 7 end

        -- Evita que se dispare dos veces sobre el mismo strum
        if pincers[note] then return end

        local dv = downscroll and -1 or 1
        local startY = getPropertyFromGroup('strumLineNotes', note, 'y')

        cancelTween('TerminationNoteAlpha'..note)
        pincers[note] = {attached = false, startY = startY, speed = speed}

        local name = 'TermOutPincer'..note
        createPincer(note, startY - (DISTANCE * dv))
        doTweenY('TermOutIn'..note, name, startY, ENTER_TIME, 'cubeOut')
    end
end

function onTweenCompleted(tag)
    -- La pinza llegó al strum: lo agarra y lo sube
    local n = string.match(tag, '^TermOutIn(%d+)$')
    if n then
        n = tonumber(n)
        local data = pincers[n]
        if not data then return end

        local dv = downscroll and -1 or 1
        local lift = math.max(data.speed - ENTER_TIME, 0.3)

        data.attached = true
        setPincerGraphic('TermOutPincer'..n, false)

        noteTweenY('TermOutLift'..n, n, data.startY - (DISTANCE * dv), lift, 'cubeIn')
        noteTweenAlpha('TerminationNoteAlpha'..n, n, 0, lift, 'cubeIn')
        return
    end

    -- La subida terminó: se limpia todo
    n = string.match(tag, '^TermOutLift(%d+)$')
    if n then
        n = tonumber(n)
        local data = pincers[n]
        if not data then return end

        removeLuaSprite('TermOutPincer'..n, true)
        -- El strum queda invisible pero de vuelta en su posición original
        setPropertyFromGroup('strumLineNotes', n, 'y', data.startY)
        pincers[n] = nil
    end
end
