local enable = true
local noteAngle = 0
local angleStyle = 0

local function getStrumCount()
    local total = tonumber(getProperty('strumLineNotes.length'))
    total = math.floor(tonumber(total) or 0)
    if total < 8 then
        local lanes = tonumber(activeKeyCount)
        if lanes == nil then lanes = 4 end
        total = math.floor(lanes) * 2
    end
    return total
end

local function applyAngleToAll(angle)
    local total = getStrumCount()
    for strumLineNotes = 0, total - 1 do
        setPropertyFromGroup('strumLineNotes',strumLineNotes,'angle',angle)
    end
end

function onEvent(name,v1)
    if name == 'Change Key Count' then
        if angleStyle == 1 or angleStyle == 2 then
            applyAngleToAll(noteAngle)
        end
        return
    end
    if name == 'Rotating' then
        angleStyle = tonumber(v1) or 0
        if angleStyle == 0 then
            local total = getStrumCount()
            for strumNotes = 0, total - 1 do
                noteTweenAngle('NoteBackAngle'..strumNotes,strumNotes,-360,0.8,'quadInOut')
            end
        end
    end
end

function setNoteAngle()
    noteAngle = (noteAngle + 22.5)%360
    applyAngleToAll(noteAngle)
end

function onStepHit()
    if enable then
        if angleStyle == 1 then
            if curStep % 2 == 0 then
                setNoteAngle()
            end
        elseif angleStyle == 2 then
            setNoteAngle()
        end
    end
end
