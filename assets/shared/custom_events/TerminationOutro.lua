local PINCER_CLOSE = 'hazard/qt-port/pincer-close'
local PINCER_OPEN = 'hazard/qt-port/pincer-open'
local DISTANCE = 500
local ENTER_TIME = 0.3
local pincers = {}   -- [note] = {attached = bool, startY = number, speed = number}
local activeLaneCount = 4
local opponentNotesCache = nil

local function getActiveLaneCount()
    local count = tonumber(activeKeyCount)
    if count == nil then
        count = tonumber(getProperty('playerStrums.length'))
    end
    if count == nil then
        count = tonumber(getProperty('opponentStrums.length'))
    end
    if count == nil then
        local total = tonumber(getProperty('strumLineNotes.length'))
        if total ~= nil then count = total / 2 end
    end
    count = math.floor(tonumber(count) or 4)
    if count < 4 then count = 4 end
    if count > 18 then count = 18 end
    return count
end

local function getStrumCount(lanes)
    local total = tonumber(getProperty('strumLineNotes.length'))
    total = math.floor(tonumber(total) or 0)
    if total < 8 then
        total = (lanes or activeLaneCount) * 2
    end
    return total
end

local function isOpponentNotesEnabled()
    if opponentNotesCache == nil then
        local value = opponentNotesEnabled
        if value == nil then
            value = getPropertyFromClass('backend.ClientPrefs', 'data.opponentStrums')
        end
        opponentNotesCache = (value ~= false)
    end
    return opponentNotesCache
end

local function physicalLaneFor(logicalLane)
    if activeLaneCount <= 4 then return logicalLane end
    return math.floor(logicalLane * (activeLaneCount - 1) / 3 + 0.5)
end

-- Logical notes: 0..3 = opponent lanes, 4..7 = player lanes.
local function strumIndexForNote(note)
    note = math.floor(tonumber(note) or 0)
    if note < 4 then
        return physicalLaneFor(note)
    end
    return activeLaneCount + physicalLaneFor((note - 4) % 4)
end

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
    if name == 'Change Key Count' then
        activeLaneCount = getActiveLaneCount()
        return
    end
    if name == 'TerminationOutro' then
        local logicalNote = tonumber(v1) or 0
        local speed = tonumber(v2) or 1.45

        if logicalNote < 0 then logicalNote = 0 end
        if logicalNote > 7 then logicalNote = 7 end

        -- Con las notas del oponente desactivadas no se colocan sus pinzas.
        if logicalNote < 4 and not isOpponentNotesEnabled() then return end

        activeLaneCount = getActiveLaneCount()
        local note = strumIndexForNote(logicalNote)
        local total = getStrumCount()
        if note < 0 or note >= total then return end

        -- Evita que se dispare dos veces sobre el mismo strum
        if pincers[note] then return end

        local dv = downscroll and -1 or 1
        local startY = getPropertyFromGroup('strumLineNotes', note, 'y')

        cancelTween('TerminationNoteAlpha'..note)
        pincers[note] = {attached = false, startY = startY, speed = speed}

        local pincerName = 'TermOutPincer'..note
        createPincer(note, startY - (DISTANCE * dv))
        doTweenY('TermOutIn'..note, pincerName, startY, ENTER_TIME, 'cubeOut')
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
