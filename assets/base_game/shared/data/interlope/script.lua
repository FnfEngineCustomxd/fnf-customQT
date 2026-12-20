local introPlayed = false
local alreadyCutscene = false
local defaultX = {}
local defaultY = {}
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
    for strumNotes = 0,7 do
        table.insert(defaultX,#defaultX + 1,getPropertyFromGroup('strumLineNotes',strumNotes,'x'))
        table.insert(defaultY,#defaultY + 1,getPropertyFromGroup('strumLineNotes',strumNotes,'y'))
    end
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
    if curStep < 516 then
        introPlayed = true
        if alreadyCutscene then
            doTweenAlpha('skipLopeHey','skipInterlope',0.3,1.5,'quadInOut')
            runTimer('skipIntroInterlope',5)
        end
        doTweenAlpha('interlopeHUD','camHUD',1,24,'linear')
        for strumLine = 4,7 do
            setPropertyFromGroup('strumLineNotes',strumLine,'alpha',0.01)
            setPropertyFromGroup('strumLineNotes',strumLine,'angle',360)
            setPropertyFromGroup('strumLineNotes',strumLine,'x',getPropertyFromGroup('strumLineNotes',strumLine,'x') - 90)
            setPropertyFromGroup('strumLineNotes',strumLine,'y',getPropertyFromGroup('strumLineNotes',strumLine,'y') + 130)
        end
        for strumLine = 0,3 do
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
    if curStep > 496 then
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
        cancelTween('interlopeHUD')
        setProperty('camGame.alpha',1)
        setProperty('camHUD.alpha',1)
        for strumNotes = 0,7 do
            cancelTween(strumNotes..'NoteX')
            cancelTween(strumNotes..'NoteY')
            cancelTween(strumNotes..'NoteAngle')
            cancelTween(strumNotes..'NoteAlpha')
            setPropertyFromGroup('strumLineNotes',strumNotes,'x',defaultX[strumNotes + 1])
            setPropertyFromGroup('strumLineNotes',strumNotes,'y',defaultY[strumNotes + 1])
            setPropertyFromGroup('strumLineNotes',strumNotes,'angle',0)
            if strumNotes > 3 then
                setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',1)
            else
                setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',0.325)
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
    if name == '??????' and introPlayed and v2 ~= '' then
        if v2 ~= '5' then
            if getSongPosition() < 48350 then
                local group = tonumber(v2)
                if group == nil then
                    group = 0
                end
                group = group + 3
                noteTweenAlpha(group..'NoteAlpha',group,1,6,'quadOut')
                noteTweenAngle(group..'NoteAngle',group,0,6,'quadOut')
                noteTweenX(group..'NoteX',group,getPropertyFromGroup('strumLineNotes',group,'x') + 90,6,'quadOut')
                if not downScroll then
                    noteTweenY(group..'NoteY',group,getPropertyFromGroup('strumLineNotes',group,'y') - 130,6,'quadOut')
                else
                    noteTweenY(group..'NoteY',group,getPropertyFromGroup('strumLineNotes',group,'y') + 130,6,'quadOut')
                end
            end
        else
            for strumNotes = 0,3 do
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