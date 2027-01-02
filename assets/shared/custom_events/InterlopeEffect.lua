local modChart = 0
local modChartSpeed = 0
local curSpeed = 1
local defaultX = {}
local activeLaneCount = 0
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

-- Re-captura las posiciones base cuando la cancion cambia de cantidad de carriles.
local function refreshDefaults(force)
    local lanes = getActiveLaneCount()
    local total = getStrumCount(lanes)
    if not force and lanes == activeLaneCount and #defaultX == total then
        return
    end
    activeLaneCount = lanes
    defaultX = {}
    for i = 0, total - 1 do
        defaultX[i + 1] = getPropertyFromGroup('strumLineNotes', i, 'x')
    end
end

function onCreatePost()
    makeAnimatedLuaSprite('Amelia','hazard/inhuman-port/ameliaTaunt',272,260)
    addAnimationByPrefix('Amelia','laugh1','Amelia_Chuckle',24,true)
    addAnimationByPrefix('Amelia','laugh2','Amelia_Laugh',30,true)
    setScrollFactor('Amelia',0,0)
    scaleObject('Amelia',1.3,1.3)
    setProperty('Amelia.offset.x',0)
    setProperty('Amelia.offset.y',-350)
    setProperty('Amelia.alpha',0.001)
    addLuaSprite('Amelia',false)
    screenCenter('Amelia')
    refreshDefaults(true)
end

function onUpdate(elapsed)
    refreshDefaults(false)
    if modChart == 4 then
        modChartSpeed = getProperty('modChartX.x')
        local total = #defaultX
        local wave = math.sin((getSongPosition()/(stepCrochet*32))*math.pi) * -200
        for strumNotes = 0, total - 1 do
            local base = defaultX[strumNotes + 1]
            setPropertyFromGroup('strumLineNotes',strumNotes,'x',lerp(base,base + wave,modChartSpeed))
        end
    elseif modChart == 6 then
        setProperty('songSpeed',getProperty('modChartX.x'))
    end
end

function AmeliaAnim(anim)
    local offsetX = 0
    if anim == 'laugh2' then
        offsetX = -150
    end
    playAnim('Amelia',anim,false)
    setProperty('Amelia.offset.x',offsetX)
end

function byeAmelia()
    cancelTween('HeyAmelia')
    setProperty('Amelia.alpha',0)
end

function onEvent(name,v1,v2)
    if name == 'Change Key Count' then
        refreshDefaults(true)
        return
    end
    if name ~= 'InterlopeEffect' and name ~= '??????' then return end

    refreshDefaults(false)
    local lanes = activeLaneCount
    local total = #defaultX
    local oppOn = isOpponentNotesEnabled()

    if v1 == '4' or v1 == '6' then
        makeLuaSprite('modChartX',curSpeed)
    else
        removeLuaSprite('modChartX',true)
    end
    if v1 == '' then
    --[[
        for strumNotes = 0,total - 1 do
            noteTweenX('InterlopeTweenAlpha'..strumNotes,strumNotes,defaultX[strumNotes + 1],0.4,'quadInOut')
        end
        modChart = 0
    ]]--
    elseif v1 == '4' then
        setProperty('modChartX.x',0)
        modChartSpeed = 0
        doTweenX('InterlopeTween','modChartX',1,6,'linear')
    elseif v1 == '6' then
        curSpeed = getProperty('songSpeed')
        setProperty('modChartX.x',curSpeed)
    end
    modChart = tonumber(v1)
    if v2 == '5' then
        AmeliaAnim('laugh1')
        setProperty('Amelia.alpha',0.3)
        if oppOn then
            for strumNotes = 0, lanes - 1 do
                setPropertyFromGroup('strumLineNotes',strumNotes,'color',getColorFromHex('FF808080'))
                noteTweenAlpha('InterlopeTweenAlpha'..strumNotes,strumNotes,0.325,0.55,'linear')
            end
        end
    elseif v2 == '6' or v2 == '9' or v2 == '11' then
        byeAmelia()
    elseif v2 == '8' then
        AmeliaAnim('laugh1')
        doTweenAlpha('HeyAmelia','Amelia',0.55,0.3,'linear')
    elseif v2 == '10' then
        AmeliaAnim('laugh2')
        doTweenAlpha('HeyAmelia','Amelia',0.8,0.3,'linear')
        if oppOn then
            for strumNotes = 0, lanes - 1 do
                local playerStrum = lanes + strumNotes
                local playerX = getPropertyFromGroup('strumLineNotes',playerStrum,'x')
                setPropertyFromGroup('strumLineNotes',strumNotes,'color',getColorFromHex('FF808080'))
                setPropertyFromGroup('strumLineNotes',strumNotes,'x',playerX)
                noteTweenAlpha('InterlopeTweenAlpha'..strumNotes,strumNotes,0.4,0.5,'linear')
                noteTweenX('InterlopeTweenX'..strumNotes,strumNotes,playerX - 600,0.7,'quadOut')
            end
        end
    elseif v2 == '13' then
        for strumLineNotes = 0, total - 2 do
            noteTweenAlpha('InterlopeTweenAlpha'..strumLineNotes,strumLineNotes,0,1,'linear')
        end
    elseif v2 == '14' then
        noteTweenAlpha('notesTween7',total - 1,0.37,1,'linear')
    elseif v2 == '15' then
        doTweenAlpha('byeHUD','camHUD',0,0.37,'linear')

    elseif v2 == '16' then
        if oppOn then
            for strumNotes = 0, lanes - 1 do
                noteTweenAlpha('InterlopeTweenAlpha'..strumNotes,strumNotes,0,0.45,'linear')
            end
        end
        for strumNotes = lanes, total - 1 do
            noteTweenX('InterlopeTweenX'..strumNotes,strumNotes,defaultX[strumNotes + 1],0.8,'quadOut')
        end
    elseif v2 == '17' then
        if oppOn then
            for strumLineNotes = 0, lanes - 1 do
                local targetX = getPropertyFromGroup('strumLineNotes',lanes + strumLineNotes,'x')
                noteTweenX('InterlopeTweenX'..strumLineNotes,strumLineNotes,targetX,7,'quadInOut')
            end
        end
    elseif v2 == '18' then
        if oppOn then
            for strumNotes = 0, lanes - 1 do
                noteTweenAlpha('InterlopeTweenAlpha'..strumNotes,strumNotes,0,0.75,'linear')
                noteTweenX('InterlopeTweenX'..strumNotes,strumNotes,defaultX[strumNotes + 1],0.75,'quadInOut')
            end
        end
    elseif v2 == '19' then
        for strumNotes = lanes, total - 1 do
            noteTweenX('InterlopeTweenX'..strumNotes,strumNotes,defaultX[strumNotes + 1],0.8,'linear')
        end
    end
end

function lerp(a, b, k)
    return a * (1-k) + b * k
end

function onBeatHit()
    if modChart == 3 or modChart == 5 then
        refreshDefaults(false)
        local lanes = activeLaneCount
        local total = getStrumCount(lanes)
        local x = 300
        if curBeat % 2 == 1 then
            x = -300
        end
        local oppOn = isOpponentNotesEnabled()
        for strumLineNotes = 0, total - 1 do
            local base
            if strumLineNotes < lanes then
                if oppOn then
                    base = defaultX[lanes + strumLineNotes + 1]
                    if base ~= nil then
                        setPropertyFromGroup('strumLineNotes',strumLineNotes,'x',base + x)
                    end
                end
            else
                base = defaultX[strumLineNotes + 1]
                if base ~= nil then
                    setPropertyFromGroup('strumLineNotes',strumLineNotes,'x',base - x)
                end
            end
        end
    elseif modChart == 6 then
        setProperty('modChartX.x',1)
        doTweenX('songSpeedTween','modChartX',curSpeed,0.37,'sineOut')
    end
end
