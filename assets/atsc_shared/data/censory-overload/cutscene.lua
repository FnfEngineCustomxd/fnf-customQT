local curState = 0
local allowCountDown = true
local allowCutscene = true
function onStartCountdown()
    if not allowCountDown then
        curState = curState + 1
        if allowCutscene then
            runTimer('qtAppear',1)
        end
        if curState == 2 and allowCutscene or curState == 1 and not allowCutscene then
            startDialogue('dialogue')
            setProperty('camHUD.visible',true)
            allowCountDown = true
        end
        return Function_Stop;
    end
end
function onCreate()
    if isStoryMode and getPropertyFromClass('PlayState','seenCutscene') ~= true then
        allowCountDown = false
        if allowCutscene then
            precacheSound('hazard/music-box-horror')
            makeAnimatedLuaSprite('CensoryBG','hazard/qt-port/stage/horrorbg',-600,-300)
            addAnimationByPrefix('CensoryBG','idle','Symbol 10 instance',24,false)
            setScrollFactor('CensoryBG',0,0)
            addLuaSprite('CensoryBG',true)

            makeAnimatedLuaSprite('CensoryQT','hazard/qt-port/cutscenev3',100,0)
            scaleObject('CensoryQT',0.875,0.875)
            addAnimationByPrefix('CensoryQT','idle','final_edited',24,false)
            setProperty('CensoryQT.alpha',0.001)
            setScrollFactor('CensoryQT',0,0)
            setProperty('CensoryQT.offset.x',0)
            setProperty('CensoryQT.offset.y',0)
            addLuaSprite('CensoryQT',true)

            makeLuaSprite('CensoryFlash',nil,-600,-300)
            makeGraphic('CensoryFlash',screenWidth*3,screenHeight*3,'FFFFFF')
            setProperty('CensoryFlash.alpha',0.001)
            addLuaSprite('CensoryFlash',true)

            setPropertyFromClass('PlayState','seenCutscene',true)
            setProperty('inCutscene',true)
        end
    else
        allowCutscene = false
    end
end
function onCreatePost()
    if allowCutscene and not allowCountDown then
        setProperty('camHUD.visible',false)
    end
end
function onTimerCompleted(tag)
    if tag == 'CensoryCutscene' then
        doTweenAlpha('QTFlash','CensoryFlash',1,3,'linear')
    elseif tag == 'qtAppear' then
        if getProperty('CensoryQT.alpha') < 1 then
            setProperty('CensoryQT.alpha',math.min(1,getProperty('CensoryQT.alpha') + 0.15))
            runTimer('qtAppear',0.3)
        else
            playSound('hazard/music-box-horror',0.8)
            objectPlayAnimation('CensoryBG','idle',true)
            objectPlayAnimation('CensoryQT','idle',true)
            runTimer('CensoryCutscene',13)
            runTimer('CensoryCutsceneEnd',20)
        end
    elseif tag == 'CensoryCutsceneEnd' then
        removeLuaSprite('CensoryBG',true)
        removeLuaSprite('CensoryQT',true)
        removeLuaSprite('CensoryFlash',true)
        startCountdown()
    end
end