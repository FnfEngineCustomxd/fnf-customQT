local PINCER_CLOSE = 'hazard/qt-port/pincer-close'
local PINCER_OPEN = 'hazard/qt-port/pincer-open'
local DISTANCE = 500      -- distancia desde la que entra la pinza
local DURATION = 1.22     -- tiempo que tarda en bajar la nota
local active = {}         -- pinzas que están cargando una nota
local handled = {}        -- notas que ya fueron tomadas por el efecto (o lo están siendo)
local pending = {}        -- pinzas recién creadas: tiempo restante (seg) antes de hacerse visibles
local REVEAL_DELAY = 0.08 -- cuánto tarda en mostrarse tras empezar a bajar (disimula el salto)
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

function onCreatePost()
    activeLaneCount = getActiveLaneCount()
    -- Las flechas se ocultan apenas existen, antes del 3-2-1,
    -- para que no se vean ya puestas antes de que la pinza las baje.
    local total = getStrumCount()
    for i = 0, total - 1 do
        setPropertyFromGroup('strumLineNotes', i, 'alpha', 0)
    end
end

function onCountdownTick(counter)
    -- Refuerzo: en cada tick del 3-2-1 nos aseguramos de que las
    -- flechas aún no "agarradas" por la pinza sigan invisibles,
    -- por si algo más las vuelve a mostrar durante la cuenta regresiva.
    local total = getStrumCount()
    for i = 0, total - 1 do
        if not handled[i] then
            setPropertyFromGroup('strumLineNotes', i, 'alpha', 0)
        end
    end
end

function onSongStart()
    songStarted = true
    activeLaneCount = getActiveLaneCount()

    -- Respaldo: cualquier flecha que NO haya sido tomada por el
    -- efecto (por si no se usa en todas las columnas) vuelve a su
    -- alpha normal para no quedarse invisible por error de chart.
    local total = getStrumCount()
    for i = 0, total - 1 do
        if not handled[i] then
            if i < activeLaneCount and not isOpponentNotesEnabled() then
                setPropertyFromGroup('strumLineNotes', i, 'alpha', 0)
            else
                setPropertyFromGroup('strumLineNotes', i, 'alpha', 1)
            end
        end
    end
end

local function setPincerGraphic(name, open)
    loadGraphic(name, open and PINCER_OPEN or PINCER_CLOSE, 522, 293)
end

local function createPincer(note, y)
    local name = 'TermInPincer'..note
    if luaSpriteExists(name) then removeLuaSprite(name, true) end

    makeLuaSprite(name, PINCER_CLOSE, 0, 0)
    setObjectCamera(name, 'hud')
    setProperty(name..'.alpha', 0) -- oculta mientras se configura, evita el salto visual al crearse
    setPincerGraphic(name, false)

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
    active[note] = true
    pending[note] = REVEAL_DELAY -- se hará visible tras REVEAL_DELAY segundos, ya bajando
end

local songStarted = false

function onUpdate(elapsed)
    -- Pinzas recién creadas: se mantienen invisibles un instante
    -- mientras la nota ya empezó a bajar, y recién entonces se
    -- revelan, así el movimiento disimula cualquier salto inicial.
    for note, timeLeft in pairs(pending) do
        timeLeft = timeLeft - elapsed
        if timeLeft <= 0 then
            setProperty('TermInPincer'..note..'.alpha', 1)
            pending[note] = nil
        else
            pending[note] = timeLeft
        end
    end

    -- La pinza sigue al strum mientras lo carga
    for note, _ in pairs(active) do
        local name = 'TermInPincer'..note
        setProperty(name..'.x', getPropertyFromGroup('strumLineNotes', note, 'x'))
        setProperty(name..'.y', getPropertyFromGroup('strumLineNotes', note, 'y'))
    end

    -- Blindaje: si algo del engine (botplay, ghost tap, anti-mash, etc.)
    -- resetea el alpha de una nota aún no agarrada por la pinza, la
    -- volvemos a ocultar en el mismo frame. Solo corre antes de que
    -- arranque la canción, para no interferir con el gameplay normal.
    if not songStarted then
        local total = getStrumCount()
        for i = 0, total - 1 do
            if not handled[i] and getPropertyFromGroup('strumLineNotes', i, 'alpha') ~= 0 then
                setPropertyFromGroup('strumLineNotes', i, 'alpha', 0)
            end
        end
    end
end

function onEvent(name, v1, v2)
    if name == 'Change Key Count' then
        activeLaneCount = getActiveLaneCount()
        return
    end
    if name == 'TerminationIntro' then
        cameraShake('game', 0.002, 1)
        cameraShake('hud', 0.002, 1)
        activeLaneCount = getActiveLaneCount()

        local lane = tonumber(v1) or 0
        local character = tostring(v2):lower()
        local isPlayer = character == 'player'
        local alpha = 1

        if not isPlayer and not isOpponentNotesEnabled() then
            return
        end

        if not isPlayer and middlescroll then
            alpha = 0.35
        end

        local logicalNote = lane + (isPlayer and 4 or 0)
        local note = strumIndexForNote(logicalNote)
        local total = getStrumCount()
        if note < 0 or note >= total then return end

        local dv = downscroll and -1 or 1
        local targetY = getPropertyFromGroup('strumLineNotes', note, 'y') - (25 * dv)
        local startY = targetY - (DISTANCE * dv)

        handled[note] = true
        cancelTween('TermY'..note)
        setPropertyFromGroup('strumLineNotes', note, 'alpha', alpha)
        setPropertyFromGroup('strumLineNotes', note, 'y', startY)

        createPincer(note, startY)
        noteTweenY('TermY'..note, note, targetY, DURATION, 'cubeOut')
    end
end

function onTweenCompleted(tag)
    -- La nota llegó a su lugar: la pinza se abre y se va
    local n = string.match(tag, '^TermY(%d+)$')
    if n then
        n = tonumber(n)
        local name = 'TermInPincer'..n
        if active[n] then
            active[n] = nil
            local dv = downscroll and -1 or 1
            setPincerGraphic(name, true)
            doTweenY('TermPincerBye'..n, name, getProperty(name..'.y') - (DISTANCE * dv), 0.3, 'backIn')
        end
        return
    end

    -- La pinza salió de pantalla: se elimina
    n = string.match(tag, '^TermPincerBye(%d+)$')
    if n then
        removeLuaSprite('TermInPincer'..n, true)
    end
end
