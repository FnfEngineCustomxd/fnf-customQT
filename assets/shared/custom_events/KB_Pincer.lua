local style = 0
local songStarted = false
local enableModChart = false
local defaultX = {}
local defaultY = {}
local enablePincerFix = {false,false,false,false,false,false,false,false}
-- Logical notes: 0..3 = opponent lanes 0..3, 4..7 = player lanes 0..3.
-- In multi-key charts these are mapped to the current active lane count.
local pincerNotes = {4,5,6,7,0,1,2,3}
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

-- Re-caches the base position of every strum whenever the key count changes.
local function refreshDefaults(force)
    local lanes = getActiveLaneCount()
    local total = getStrumCount(lanes)
    if not force and lanes == activeLaneCount and #defaultX == total and #defaultY == total then
        return
    end
    activeLaneCount = lanes
    defaultX = {}
    defaultY = {}
    for i = 0, total - 1 do
        defaultX[i + 1] = getPropertyFromGroup('strumLineNotes', i, 'x')
        defaultY[i + 1] = getPropertyFromGroup('strumLineNotes', i, 'y')
    end
end

-- Keeps the 4 logical lanes per side spread across the current lane count
-- (for 4K this is exactly 0,1,2,3).
local function physicalLaneFor(logicalLane)
    if activeLaneCount <= 4 then return logicalLane end
    return math.floor(logicalLane * (activeLaneCount - 1) / 3 + 0.5)
end

-- Converts a logical note (0..7) to its index in strumLineNotes:
-- opponent lanes first, then player lanes.
local function strumIndexForNote(note)
    note = math.floor(tonumber(note) or 0)
    if note < 4 then
        return physicalLaneFor(note)
    end
    return activeLaneCount + physicalLaneFor((note - 4) % 4)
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

-- Physical target for a pincer. With opponent notes disabled, opponent-side
-- pincers are moved to the equivalent player lane so no pinza is left over an
-- invisible opponent arrow.
local function pincerStrumIndex(logicalNote)
    logicalNote = math.floor(tonumber(logicalNote) or 0)
    if not isOpponentNotesEnabled() and logicalNote < 4 then
        return activeLaneCount + physicalLaneFor(logicalNote)
    end
    return strumIndexForNote(logicalNote)
end

local function defaultNoteX(note)
    local index = strumIndexForNote(note)
    local value = defaultX[index + 1]
    if value == nil then
        value = getPropertyFromGroup('strumLineNotes', index, 'x')
    end
    return value
end

local function defaultNoteY(note)
    local index = strumIndexForNote(note)
    local value = defaultY[index + 1]
    if value == nil then
        value = getPropertyFromGroup('strumLineNotes', index, 'y')
    end
    return value
end

local BASE_LANE_WIDTH = 160 * 0.7
-- Escala los desplazamientos de 4K al tamano real de los carriles multi-key.
local function laneScale()
    local width = tonumber(noteSwagWidth)
    if (width == nil or width <= 0) and #defaultX >= 2 then
        width = math.abs(defaultX[2] - defaultX[1])
    end
    if width == nil or width <= 0 then return 1 end
    local scale = width / BASE_LANE_WIDTH
    if scale > 1 then scale = 1 end
    if scale < 0.2 then scale = 0.2 end
    return scale
end

local function tweenNoteX(tag, note, value, duration, ease)
    return noteTweenX(tag, strumIndexForNote(note), value, duration, ease)
end

local function tweenNoteY(tag, note, value, duration, ease)
    return noteTweenY(tag, strumIndexForNote(note), value, duration, ease)
end

local function tweenNoteAngle(tag, note, value, duration, ease)
    return noteTweenAngle(tag, strumIndexForNote(note), value, duration, ease)
end

-- Pinza de la barra de vida (estilos 36 y 37)
local hpState = 'none' -- none / in / drag / held / out
local hpTime = 0
local hpStart = 1
local hpTarget = 1
local hpDuration = 1.6 -- segundos que tarda en arrastrar el icono
local hpScaleX = 0.8   -- largo de la pinza (eje del brazo; antes 0.5)
local hpScaleY = 0.7   -- grosor de la pinza (antes 0.5)
local HP_FLOOR_MARGIN = 0.04 -- colchon sobre el limite de la barra KB (KB_Dodge mata con vida <= limite)
local HP_LOWER_GUARD = 0.02 -- mientras la pinza sostiene, la vida nunca baja de limite + esto (los fallos de notas no matan)
local HP_NO_HIT_TARGET = 0.5 -- 25% de la barra (vida 0-2) cuando no hay golpes de sierra
local hpAdjustX = 0    -- ajuste fino de posicion respecto al icono
local hpAdjustY = 0

function onCreate()
    precacheImage('hazard/qt-port/pincer-close')
    precacheImage('hazard/qt-port/pincer-open')
    for pincer = 1,8 do
        local name = 'KBPincer'..pincer
        makeLuaSprite(name,'hazard/qt-port/pincer-close',0,0)
        setObjectCamera(name,'hud')
        if not downscroll then
            setProperty(name..'.angle',90)
            setProperty(name..'.offset.x',220)
            setProperty(name..'.offset.y',250)
        else
            setProperty(name..'.angle',270)
            setProperty(name..'.offset.x',195)
            setProperty(name..'.offset.y',-85)
        end
    end

    -- Pinza de la barra de vida: sube desde abajo (o baja desde arriba en downscroll)
    makeLuaSprite('KBPincerHP','hazard/qt-port/pincer-close',0,0)
    setObjectCamera('KBPincerHP','hud')
    applyHpScale()
    if not downscroll then
        setProperty('KBPincerHP.angle',270)
        setProperty('KBPincerHP.offset.x',195)
        setProperty('KBPincerHP.offset.y',-85)
    else
        setProperty('KBPincerHP.angle',90)
        setProperty('KBPincerHP.offset.x',220)
        setProperty('KBPincerHP.offset.y',250)
    end
end

function onSongStart()
    refreshDefaults(true)

    songStarted = true
end

local lastPincerAlpha = {}

local function setPincerAlpha(pincer, value)
    if lastPincerAlpha[pincer] ~= value then
        lastPincerAlpha[pincer] = value
        setProperty('KBPincer'..pincer..'.alpha',value)
    end
end

function onUpdate(elapsed)
    if not songStarted then return end
    refreshDefaults(false)
    local occupied = nil
    if not isOpponentNotesEnabled() then occupied = {} end
    for pincers = 1,8 do
        local note = pincerStrumIndex(pincerNotes[pincers])
        setProperty('KBPincer'..pincers..'.x',getPropertyFromGroup('strumLineNotes',note,'x'))
        if enablePincerFix[pincers] == true then
            setProperty('KBPincer'..pincers..'.y',getPropertyFromGroup('strumLineNotes',note,'y'))
        end
        if occupied ~= nil then
            -- Con notas del oponente ocultas, las pinzas 5..8 se reubican sobre
            -- las del jugador; oculta duplicados para no superponer dos sprites.
            if occupied[note] then
                setPincerAlpha(pincers,0)
            else
                occupied[note] = true
                setPincerAlpha(pincers,1)
            end
        end
    end
    if enableModChart then
        setProperty('camHUD.angle',math.sin((getSongPosition()/(stepCrochet*4))*math.pi) * 5)
    end
end

-- Vida a la que baja/retiene la pinza:
--  * con golpes de sierra: justo encima del limite de la barra KB (kbHealthFloor, publicado por KB_Dodge.lua)
--  * sin golpes: 25% de la barra de vida
local function pincerFloorTarget()
    local floorHP = tonumber(getVar('kbHealthFloor')) or 0
    if floorHP > 0 then
        return floorHP + HP_FLOOR_MARGIN
    end
    return HP_NO_HIT_TARGET
end

function onUpdatePost(elapsed)
    if hpState == 'none' then return end

    setProperty('KBPincerHP.x',getProperty('iconP1.x') + hpAdjustX)
    if hpState == 'drag' or hpState == 'held' then
        setProperty('KBPincerHP.y',getProperty('iconP1.y') + hpAdjustY)
    end

    if hpState == 'drag' then
        hpTime = hpTime + elapsed
        local t = math.min(hpTime / hpDuration,1)
        local eased = t * t * (3 - 2 * t)
        -- el objetivo se recalcula por si el limite KB sube mientras arrastra; nunca sube la vida
        hpTarget = math.min(hpStart,pincerFloorTarget())
        setHealth(hpStart + (hpTarget - hpStart) * eased)
        if t >= 1 then
            hpState = 'held'
        end
    elseif hpState == 'held' then
        -- la pinza no deja que la vida suba mientras sostiene el icono
        hpTarget = pincerFloorTarget()
        local hp = getHealth()
        if hp > hpTarget then
            setHealth(hpTarget)
        else
            -- con barra KB: la pinza solo lleva la vida CERCA del limite, nunca debe matar por llegar a el
            -- (un fallo de nota podia bajarla hasta el limite y KB_Dodge la contaba como muerte)
            local floorHP = tonumber(getVar('kbHealthFloor')) or 0
            if floorHP > 0 and hp < floorHP + HP_LOWER_GUARD then
                setHealth(floorHP + HP_LOWER_GUARD)
            end
        end
    end
end

function applyHpScale()
    setProperty('KBPincerHP.scale.x',hpScaleX)
    setProperty('KBPincerHP.scale.y',hpScaleY)
end

function pincerHealth()
    local downvalue = 1
    if downscroll then
        downvalue = -1
    end
    local iconY = getProperty('iconP1.y') + hpAdjustY

    cancelTween('KBPincerHPIn')
    cancelTween('KBPincerHPOut')
    loadGraphic('KBPincerHP','hazard/qt-port/pincer-open',522,293)
    applyHpScale()

    hpState = 'in'
    setProperty('KBPincerHP.x',getProperty('iconP1.x') + hpAdjustX)
    setProperty('KBPincerHP.y',iconY + (500 * downvalue))
    addLuaSprite('KBPincerHP',true)
    doTweenY('KBPincerHPIn','KBPincerHP',iconY,0.3,'elasticOut')
end

function pincerHealthGrab()
    loadGraphic('KBPincerHP','hazard/qt-port/pincer-close',522,293)
    applyHpScale()
    hpStart = getHealth()
    hpTarget = math.min(hpStart,pincerFloorTarget())
    hpTime = 0
    hpState = 'drag'
end

function pincerHealthRelease()
    if hpState == 'none' or hpState == 'out' then return end
    local downvalue = 1
    if downscroll then
        downvalue = -1
    end

    cancelTween('KBPincerHPIn')
    loadGraphic('KBPincerHP','hazard/qt-port/pincer-open',522,293)
    applyHpScale()
    hpState = 'out'
    doTweenY('KBPincerHPOut','KBPincerHP',
        getProperty('iconP1.y') + hpAdjustY + (500 * downvalue),0.3,'backIn')
end

function onTweenCompleted(tag)
    if tag == 'KBPincerHPIn' then
        pincerHealthGrab()
        return
    elseif tag == 'KBPincerHPOut' then
        removeLuaSprite('KBPincerHP',false)
        hpState = 'none'
        return
    end
    if string.find(tag,'KBPincerYBye',0,true) then
        for pincers = 1,8 do
            if tag == 'KBPincerYBye'..pincers then
                removeLuaSprite('KBPincer'..pincers,false)
            end
        end
    end
end

function pincer(id,goAway)
    local downvalue = 1
    if downscroll then
        downvalue = -1
    end

    local pincer = id
    local note = pincerStrumIndex(pincerNotes[pincer])
    local name = 'KBPincer'..pincer

    cancelTween('KBPincerYBye'..pincer)
    cancelTween('KBPincerYHey'..pincer)
    pincerOpen(pincer)

    if not goAway then
        setProperty(name..'.y',
            getPropertyFromGroup('strumLineNotes',note,'y') - (500 * downvalue))
        addLuaSprite(name,true)

        doTweenY(
            'KBPincerYHey'..pincer,
            name,
            getPropertyFromGroup('strumLineNotes',note,'y'),
            0.3,
            'elasticOut'
        )
    else
        doTweenY(
            'KBPincerYBye'..pincer,
            name,
            getPropertyFromGroup('strumLineNotes',note,'y') - (500 * downvalue),
            0.3,
            'backIn'
        )
    end
end

function pincerOpen(pincer)
    table.remove(enablePincerFix,pincer)
    table.insert(enablePincerFix,pincer,false)
    loadGraphic('KBPincer'..pincer,'hazard/qt-port/pincer-open',522,293)
end

function pincerGrab(pincer)
    table.remove(enablePincerFix,pincer)
    table.insert(enablePincerFix,pincer,true)
    cancelTween('KBPincerYHey'..pincer)
    loadGraphic('KBPincer'..pincer,'hazard/qt-port/pincer-close',522,293)
end

function onEvent(name,v1,v2)
    refreshDefaults(false)
    if name == 'KB_Pincer' then
        style = tonumber(v1)
        if style == nil then
            style = 0
        end
        local sc = laneScale()
        local function s(value)
            return value * sc
        end
        if style == 0 then
            pincer(3,false)
        elseif style == 1 then
            pincerGrab(3)
            local y = s(70)
            if downscroll then
                y = y *-1
            end
            tweenNoteY('modKBTweenY6',6,defaultNoteY(6)+y,0.25,'quadOut')
        elseif style == 2 then
            pincer(3,true)
        elseif style == 3 then
            pincer(1,false)
            pincer(3,false)
        elseif style == 4 then
            pincerGrab(1)
            pincerGrab(3)
            local y = s(62)
            tweenNoteX('modKBTweenX6',6,defaultNoteX(6),0.25,'quadOut')
            tweenNoteY('modKBTweenY6',6,defaultNoteY(6),0.25,'quadOut')
            if downscroll then
                y = y *-1
            end
            tweenNoteX('modKBTweenX4',4,defaultNoteX(4) - s(25),0.25,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4) + y,0.25,'quadOut')

        elseif style == 5 then
            pincer(1,true)
            pincer(3,true)
        elseif style == 6 then
            pincer(1,false)
            pincer(2,false)
            pincer(4,false)
        elseif style == 7 then
            pincerGrab(1)
            pincerGrab(2)
            pincerGrab(4)
            tweenNoteX('modKBTweenX4',4,defaultNoteX(4),0.25,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4),0.25,'quadOut')
            local downvalue = 1
            if downscroll then
                downvalue = -1
            end
            tweenNoteX('modKBTweenX5',5,defaultNoteX(5) + s(11),0.25,'quadOut')
            tweenNoteY('modKBTweenY5',5,defaultNoteY(5) + (s(70) * downvalue),0.25,'quadOut')
            tweenNoteX('modKBTweenX7',7,defaultNoteX(7) + s(50),0.25,'quadOut')
            tweenNoteY('modKBTweenY7',7,defaultNoteY(7) + (s(40) * downvalue),0.25,'quadOut')
        elseif style == 8 then
            pincer(1,true)
            pincer(2,true)
            pincer(4,true)
        elseif style == 9 then
            for pincers = 1,4 do
                pincer(pincers,false)
            end
        elseif style == 10 then
            local downvalue = 1
            if downscroll then
                downvalue = -1
            end
            for pincers = 1,4 do
                pincerGrab(pincers)
            end

            local angle4 = -40
            local angle7 = 40
            if middlescroll then
                angle4 = 40
                angle7 = -40
            end

            tweenNoteX('modKBTweenX4',4,defaultNoteX(4) - s(16),0.25,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4) + (s(32) * downvalue),0.25,'quadOut')
            tweenNoteAngle('modKBTweenAngle4',4,angle4,0.25,'linear')

            tweenNoteX('modKBTweenX5',5,defaultNoteX(5),0.25,'quadOut')
            tweenNoteY('modKBTweenY5',5,defaultNoteY(5) - (s(11) * downvalue),0.25,'quadOut')

            tweenNoteX('modKBTweenX6',6,defaultNoteX(6),0.25,'quadOut')
            tweenNoteY('modKBTweenY6',6,defaultNoteY(6) - (s(11) * downvalue),0.25,'quadOut')

            tweenNoteX('modKBTweenX7',7,defaultNoteX(7) + s(16),0.25,'quadOut')
            tweenNoteY('modKBTweenY7',7,defaultNoteY(7) + (s(32) * downvalue),0.25,'quadOut')
            tweenNoteAngle('modKBTweenAngle7',7,angle7,0.25,'linear')
        elseif style == 11 then
            for pincers = 1,4 do
                pincer(pincers,true)
            end
        elseif style == 12 then
            pincer(1,false)
            pincer(4,false)
        elseif style == 13 then
            pincerGrab(1)
            pincerGrab(4)

            tweenNoteY('modKBTweenX4',4,defaultNoteY(4) + s(75),0.9,'quadInOut')
            tweenNoteY('modKBTweenX7',7,defaultNoteY(7)- s(75),0.9,'quadInOut')
        elseif style == 14 then
            tweenNoteX('modKBTweenX4',4,defaultNoteX(7),0.9,'quadInOut')
            tweenNoteX('modKBTweenX7',7,defaultNoteX(4),0.9,'quadInOut')

        elseif style == 15 then
            tweenNoteY('modKBTweenY4',4,defaultNoteY(7),0.75,'quadInOut')
            tweenNoteY('modKBTweenY7',7,defaultNoteY(4),0.75,'quadInOut')

            tweenNoteAngle('modKBTweenAngle4',4,0,0.7,'linear')
            tweenNoteAngle('modKBTweenAngle7',7,0,0.7,'linear')

        elseif style == 16 then
            pincer(1,true)
            pincer(2,false)
            pincer(3,false)
            pincer(4,true)
        elseif style == 17 then
            pincerGrab(2)
            pincerGrab(3)
            tweenNoteX('modKBTweenX5',5,defaultNoteX(5),0.75,'quadInOut')
            tweenNoteX('modKBTweenX6',6,defaultNoteX(6),0.75,'quadInOut')

            tweenNoteY('modKBTweenX5',5,defaultNoteY(5) + s(75),0.75,'quadInOut')
            tweenNoteY('modKBTweenX6',6,defaultNoteY(6)- s(75),0.75,'quadInOut')

        elseif style == 18 then
            tweenNoteX('modKBTweenX5',5,defaultNoteX(6),0.9,'quadInOut')
            tweenNoteX('modKBTweenX6',6,defaultNoteX(5),0.9,'quadInOut')
        elseif style == 19 then
            tweenNoteY('modKBTweenY5',5,defaultNoteY(6),0.75,'quadInOut')
            tweenNoteY('modKBTweenY6',6,defaultNoteY(5),0.75,'quadInOut')
        elseif style == 20 then
            pincer(2,true)
            pincer(3,true)

        elseif style == 21 then
            local strumCount = getStrumCount()
            for strumLine = 0, strumCount - 1 do
                noteTweenX('modKBTweenX'..strumLine,strumLine,defaultX[strumLine + 1],0.75,'quadinOut')
                noteTweenY('modKBTweenY'..strumLine,strumLine,defaultY[strumLine + 1],0.75,'quadinOut')
            end
        elseif style == 22 then
            table.remove(pincerNotes,1)
            table.insert(pincerNotes,1,0)
            if middlescroll then
                table.remove(pincerNotes,4)
                table.insert(pincerNotes,4,3)
            end

            pincer(1,false)
            pincer(4,false)
        elseif style == 23 then
            enableModChart = true
            pincerGrab(1)
            pincerGrab(4)

        elseif style == 24 then
            enableModChart = false
            doTweenAngle('modKBcamHUD','camHUD',0,0.25,'quadOut')
            pincer(1,true)
            pincer(4,true)

            table.remove(pincerNotes,1)
            table.insert(pincerNotes,1,4)
            if middlescroll then
                table.remove(pincerNotes,4)
                table.insert(pincerNotes,4,7)
            end
        elseif style == 25 then
            pincer(5,false)
            if middlescroll then
                pincer(8,false)
            else
                pincer(1,false)
            end
        elseif style == 26 then
            enableModChart = true
            pincerGrab(5)
            if middlescroll then
                pincerGrab(8)
            else
                pincerGrab(1)
            end
        elseif style == 27 then
            enableModChart = false
            doTweenAngle('modKBcamHUD','camHUD',0,0.25,'quadOut')
            pincer(5,true)
            if middlescroll then
                pincer(8,true)
            else
                pincer(1,true)
            end
        elseif style == 28 then
            if not middlescroll then
                pincer(1,false)
                pincer(2,false)
                pincer(3,false)
                pincer(4,false)
            end

            pincer(5,false)
            pincer(6,false)
            pincer(7,false)
            pincer(8,false)
        elseif style == 29 then
            if not middlescroll then
                pincerGrab(1)
                pincerGrab(2)
                pincerGrab(3)
                pincerGrab(4)

                tweenNoteX('modKBTweenX4',4,defaultNoteX(4) - s(320),0.75,'quadInOut')
                tweenNoteY('modKBTweenY4',4,defaultNoteY(4),0.75,'quadInOut')

                tweenNoteX('modKBTweenX5',5,defaultNoteX(5) - s(320),0.75,'quadInOut')
                tweenNoteY('modKBTweenY5',5,defaultNoteY(5),0.75,'quadInOut')

                tweenNoteX('modKBTweenX6',6,defaultNoteX(6) - s(320),0.75,'quadInOut')
                tweenNoteY('modKBTweenY6',6,defaultNoteY(6),0.75,'quadInOut')

                tweenNoteX('modKBTweenX7',7,defaultNoteX(7) - s(320),0.75,'quadInOut')
                tweenNoteY('modKBTweenY7',7,defaultNoteY(7),0.75,'quadInOut')
            end

            pincerGrab(5)
            pincerGrab(6)
            pincerGrab(7)
            pincerGrab(8)

            local opponentY = s(75)

            if downscroll then
                opponentY = -s(75)
            end

            tweenNoteX('modKBTweenX0',0,defaultNoteX(0) - s(700),0.75,'quadOut')
            tweenNoteY('modKBTweenY0',0,defaultNoteY(0) + opponentY,0.75,'quadOut')

            tweenNoteX('modKBTweenX1',1,defaultNoteX(1) - s(700),0.75,'quadOut')
            tweenNoteY('modKBTweenY1',1,defaultNoteY(1) + opponentY,0.75,'quadOut')

            if not middlescroll then
                tweenNoteX('modKBTweenX2',2,defaultNoteX(2) - s(700),0.75,'quadOut')
                tweenNoteY('modKBTweenY2',2,defaultNoteY(2) + opponentY,0.75,'quadOut')

                tweenNoteX('modKBTweenX3',3,defaultNoteX(3) - s(700),0.75,'quadOut')
                tweenNoteY('modKBTweenY3',3,defaultNoteY(3) + opponentY,0.75,'quadOut')
            else
                tweenNoteX('modKBTweenX2',2,defaultNoteX(2) + s(700),0.75,'quadOut')
                tweenNoteY('modKBTweenY2',2,defaultNoteY(2) + opponentY,0.75,'quadOut')

                tweenNoteX('modKBTweenX3',3,defaultNoteX(3) + s(700),0.75,'quadOut')
                tweenNoteY('modKBTweenY3',3,defaultNoteY(3) + opponentY,0.75,'quadOut')
            end
        elseif style == 30 then
            if middlescroll then
                pincer(1,false)
                pincer(2,false)
                pincer(3,false)
                pincer(4,false)
            end
        elseif style == 31 then
            if middlescroll then
                pincerGrab(1)
                pincerGrab(2)
                pincerGrab(3)
                pincerGrab(4)
            end

            local y = s(70)

            if downscroll then
                y = -s(70)
            end

            tweenNoteY('modKBTweenY6',6,defaultNoteY(6) + y,0.2,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4) + y,0.2,'quadOut')
        elseif style == 32 then
            tweenNoteY('modKBTweenY6',6,defaultNoteY(6),0.2,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4),0.2,'quadOut')

            local y = s(70)

            if downscroll then
                y = -s(70)
            end

            tweenNoteY('modKBTweenY5',5,defaultNoteY(5) + y,0.2,'quadOut')
            tweenNoteY('modKBTweenY7',7,defaultNoteY(7) + y,0.2,'quadOut')
        elseif style == 33 then
            tweenNoteY('modKBTweenY5',5,defaultNoteY(5),0.2,'quadOut')
            tweenNoteY('modKBTweenY7',7,defaultNoteY(7),0.2,'quadOut')

            local y = s(70)

            if downscroll then
                y = -s(70)
            end

            tweenNoteY('modKBTweenY6',6,defaultNoteY(6) + y,0.2,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4) + y,0.2,'quadOut')
        elseif style == 34 then
            tweenNoteY('modKBTweenY6',6,defaultNoteY(6),0.2,'quadOut')
            tweenNoteY('modKBTweenY4',4,defaultNoteY(4),0.2,'quadOut')
        elseif style == 35 then
            for pincers = 1,8 do
                pincer(pincers,true)
            end

            local strumCount = getStrumCount()
            for strumLine = 0, strumCount - 1 do
                noteTweenX(
                    'modKBTweenX'..strumLine,
                    strumLine,
                    defaultX[strumLine + 1],
                    0.5,
                    'quadOut'
                )

                noteTweenY(
                    'modKBTweenY'..strumLine,
                    strumLine,
                    defaultY[strumLine + 1],
                    0.5,
                    'quadOut'
                )

                noteTweenAngle(
                    'modKBTweenAngle'..strumLine,
                    strumLine,
                    0,
                    0.5,
                    'quadOut'
                )
            end

            enableModChart = false

            doTweenAngle('modKBcamHUD','camHUD',0,0.5,'quadOut')
            pincerHealthRelease()
        elseif style == 36 then
            pincerHealth()
        elseif style == 37 then
            pincerHealthRelease()
        end
    end
end
