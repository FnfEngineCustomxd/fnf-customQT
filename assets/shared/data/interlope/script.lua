local introPlayed = false
local alreadyCutscene = false
local defaultX = {}
local defaultY = {}
local activeLaneCount = 0
local skipTimerStarted = false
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

function onCreate()
    if version >= '0.7' then
        setPropertyFromClass('backend.ClientPrefs','data.middleScroll',true)
    else
        setPropertyFromClass('ClientPrefs','middleScroll',true)
    end
    setProperty('skipCountdown',true)
    setProperty('skipArrowStartTween',true)

    if version >= '0.7' then
        alreadyCutscene = getPropertyFromClass('states.PlayState','seenCutscene')
    else
        alreadyCutscene = getPropertyFromClass('PlayState','seenCutscene')
    end
    if alreadyCutscene then
        makeLuaSprite('skipInterlope','hazard/inhuman-port/skip-hint',400,340)
        scaleObject('skipInterlope',1.5,1.5)
        setProperty('skipInterlope.alpha',0.001)
        setProperty('skipInterlope.offset.x',0)
        setProperty('skipInterlope.offset.y',0)--fix pos
        setObjectCamera('skipInterlope','other')
        setProperty('skipInterlope.antialiasing',false)
        addLuaSprite('skipInterlope',true)
    end
end
function onCreatePost()
    refreshDefaults(true)
    setProperty('camHUD.alpha',0)
    if version >= '0.7' then
        setPropertyFromClass('substates.GameOverSubstate','deathSoundName','hazard/inhuman_loss_sfx')
        setPropertyFromClass('substates.GameOverSubstate','loopSoundName','inhuman_gameOver')
        setPropertyFromClass('substates.GameOverSubstate','endSoundName','inhuman_gameOverEnd')
    else
        setPropertyFromClass('GameOverSubstate','deathSoundName','hazard/inhuman_loss_sfx')
        setPropertyFromClass('GameOverSubstate','loopSoundName','inhuman_gameOver')
        setPropertyFromClass('GameOverSubstate','endSoundName','inhuman_gameOverEnd')
    end
end

function onSongStart()
    refreshDefaults(false)
    if curStep < 516 then
        introPlayed = true
        if alreadyCutscene then
            doTweenAlpha('skipLopeHey','skipInterlope',0.3,1.5,'quadInOut')
            runTimer('skipIntroInterlope',5)
        end
        doTweenAlpha('interlopeHUD','camHUD',1,24,'linear')
        local lanes = activeLaneCount
        local total = #defaultX
        for strumLine = lanes, total - 1 do
            setPropertyFromGroup('strumLineNotes',strumLine,'alpha',0.01)
            setPropertyFromGroup('strumLineNotes',strumLine,'angle',360)
            setPropertyFromGroup('strumLineNotes',strumLine,'x',getPropertyFromGroup('strumLineNotes',strumLine,'x') - 90)
            setPropertyFromGroup('strumLineNotes',strumLine,'y',getPropertyFromGroup('strumLineNotes',strumLine,'y') + 130)
        end
        for strumLine = 0, lanes - 1 do
            setPropertyFromGroup('strumLineNotes',strumLine,'alpha',0)
        end
    else
        setProperty('camGame.alpha',1)
        setProperty('camHUD.alpha',1)
        setProperty('camZooming',true)
    end
end

function onTweenCompleted(tag)
    if tag == 'skipLopeBye' then
        removeLuaSprite('skipLope',true)
        alreadyCutscene = false
    end
end
function onTimerCompleted(tag)
    if tag == 'skipIntroInterlope' then
        doTweenAlpha('skipLope','skipInterlope',0,1.5,'quadInOut')
    end
end
function onDestroy()
    if version <= '0.6.3' then
        setPropertyFromClass('ClientPrefs','middleScroll',middlescroll)
    else
        setPropertyFromClass('backend.ClientPrefs','data.middleScroll',middlescroll)
    end
end
function onStepHit()
    if curStep > 496 and not skipTimerStarted then
        skipTimerStarted = true
        if version <= '0.6.3' then
            setPropertyFromClass('PlayState','seenCutscene',true)
        else
            setPropertyFromClass('states.PlayState','seenCutscene',true)
        end
        runTimer('skipIntroInterlope',5)
    end
end
function onUpdate()
    if (version <= '0.6.3' and getPropertyFromClass('PlayState','seenCutscene') or version >= '0.7') and curStep < 496 and keyboardJustPressed('SPACE') then
        refreshDefaults(false)
        local lanes = activeLaneCount
        local total = #defaultX
        cancelTween('interlopeHUD')
        setProperty('camGame.alpha',1)
        setProperty('camHUD.alpha',1)
        for strumNotes = 0, total - 1 do
            cancelTween(strumNotes..'NoteX')
            cancelTween(strumNotes..'NoteY')
            cancelTween(strumNotes..'NoteAngle')
            cancelTween(strumNotes..'NoteAlpha')
            setPropertyFromGroup('strumLineNotes',strumNotes,'x',defaultX[strumNotes + 1])
            setPropertyFromGroup('strumLineNotes',strumNotes,'y',defaultY[strumNotes + 1])
            setPropertyFromGroup('strumLineNotes',strumNotes,'angle',0)
            if strumNotes >= lanes then
                setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',1)
            elseif isOpponentNotesEnabled() then
                setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',0.325)
            else
                setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',0)
            end
        end
        if alreadyCutscene then
            cancelTimer('skipIntroInterlope')
            cancelTween('skipLope')
            removeLuaSprite('skipInterlope',true)
        end
        runHaxeCode(
            [[
                FlxG.sound.music.time = 48350;
                game.vocals.time = 48350;
                return;
            ]]
        )
    end
end
function onEvent(name,v1,v2)
    if name == 'Change Key Count' then
        refreshDefaults(true)
        return
    end
    if name == '??????' and introPlayed and v2 ~= '' then
        refreshDefaults(false)
        if v2 ~= '5' then
            if getSongPosition() < 48350 then
                local group = tonumber(v2)
                if group == nil then
                    group = 1
                end
                -- v2 = 1..4 corresponde a los 4 carriles logicos del jugador (notas 4..7).
                local logicalLane = math.max(0, math.min(3, math.floor(group) - 1))
                local strum = strumIndexForNote(4 + logicalLane)
                local total = getStrumCount()
                if strum >= 0 and strum < total then
                    noteTweenAlpha(strum..'NoteAlpha',strum,1,6,'quadOut')
                    noteTweenAngle(strum..'NoteAngle',strum,0,6,'quadOut')
                    noteTweenX(strum..'NoteX',strum,getPropertyFromGroup('strumLineNotes',strum,'x') + 90,6,'quadOut')
                    if not downscroll then
                        noteTweenY(strum..'NoteY',strum,getPropertyFromGroup('strumLineNotes',strum,'y') - 130,6,'quadOut')
                    else
                        noteTweenY(strum..'NoteY',strum,getPropertyFromGroup('strumLineNotes',strum,'y') + 130,6,'quadOut')
                    end
                end
            end
        elseif isOpponentNotesEnabled() then
            for strumNotes = 0, activeLaneCount - 1 do
                noteTweenAlpha('noteAlpha'..strumNotes,strumNotes,0.3,0.55,'linear')
            end
        end
    end
end
function onBeatHit()
    if (curBeat >= 448 and curBeat < 510) or (curBeat >= 512 and curBeat < 574) or (curBeat >= 575 and curBeat < 640) then
        triggerEvent('Add Camera Zoom','0.0075','0.015')
    end
end
