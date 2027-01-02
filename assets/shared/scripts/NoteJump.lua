local defaultY = {}
local activeLaneCount = 0
local opponentNotesCache = nil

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

local function refreshDefaults(force)
    local total = tonumber(getProperty('strumLineNotes.length'))
    total = math.floor(tonumber(total) or 0)
    local lanes = math.floor(total / 2)
    if lanes < 4 then lanes = 4 end
    if lanes > 18 then lanes = 18 end
    if not force and lanes == activeLaneCount and #defaultY == lanes then return end
    activeLaneCount = lanes
    defaultY = {}
    for i = 0, lanes - 1 do
        defaultY[i + 1] = getPropertyFromGroup('strumLineNotes', i, 'y')
    end
end

function onCreatePost()
    refreshDefaults(true)
end

function onEvent(name)
    if name == 'Change Key Count' then
        refreshDefaults(true)
    end
end

function opponentNoteHit(id,dir,type,sus)
    if sus then return end
    if not isOpponentNotesEnabled() then return end
    if string.sub(getProperty('dad.curCharacter'),0,2) ~= 'kb' then return end

    local targetY = defaultY[dir + 1]
    if targetY == nil then
        refreshDefaults(true)
        targetY = defaultY[dir + 1]
    end
    if targetY == nil then return end

    local y = 22
    if downscroll then
        y = -22
    end
    setPropertyFromGroup('strumLineNotes',dir,'y',targetY - y)
    noteTweenY('KbNote'..dir,dir,targetY, 0.126,'cubeOut')
end
