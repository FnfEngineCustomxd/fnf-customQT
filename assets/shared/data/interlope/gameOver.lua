local onInterlope = false
local restarting = false
function onCreate()
    makeAnimatedLuaSprite('InterlopeNoise','hazard/inhuman-port/noise',0,0)
    scaleObject('InterlopeNoise',1.8,1.8)
    addAnimationByPrefix('InterlopeNoise','idle','noise',48,true)
    setObjectCamera('InterlopeNoise','other')

    makeAnimatedLuaSprite('InterlopeConnection','hazard/inhuman-port/gameover/connection',0,100)
    addAnimationByPrefix('InterlopeConnection','idle','gameover-lost-loop',12,true)
    addAnimationByPrefix('InterlopeConnection','retry','gameover-lost-retry',12,true)
    setObjectCamera('InterlopeConnection','other')

    makeLuaSprite('InterlopeGray',nil,-screenWidth,-40)
    makeGraphic('InterlopeGray',screenWidth*3,20,'FF808080')
    setObjectCamera('InterlopeGray','other')
    setProperty('InterlopeGray.alpha',0.06)

    makeAnimatedLuaSprite('InterlopeRetry','hazard/inhuman-port/gameover/retry',225,400)
    setObjectCamera('InterlopeRetry','other')
    addAnimationByPrefix('InterlopeRetry','retry','gameover-retry-start',4,false)
    addAnimationByPrefix('InterlopeRetry','retry-loop','gameover-retry-loop',2,true)
    scaleObject('InterlopeRetry',0.4,0.4)
    setProperty('InterlopeRetry.offset.x',0)
    setProperty('InterlopeRetry.offset.y',0)
    
    makeAnimatedLuaSprite('InterlopeAmeliaGO','hazard/inhuman-port/ameliaTaunt',0,0)
    addAnimationByPrefix('InterlopeAmeliaGO','laugh1','Amelia_Chuckle',24,true)
    scaleObject('InterlopeAmeliaGO',0.7,0.7)
    setObjectCamera('InterlopeAmeliaGO','other')
    setProperty('InterlopeAmeliaGO.offset.x',0)
    setProperty('InterlopeAmeliaGO.offset.y',0)
    setProperty('InterlopeAmeliaGO.alpha',0.55)
end
function onUpdatePost(el)
    if onInterlope == true then
        if restarting then
            setProperty('InterlopeGray.alpha',getProperty('InterlopeGray.alpha') - (0.06 * el))
            setProperty('InterlopeConnection.alpha',getProperty('InterlopeConnection.alpha') - (1 * el))
        end
        setProperty('InterlopeGray.y',getProperty('InterlopeGray.y') + (70*el))
        if getProperty('InterlopeGray.y') >= screenHeight + 30 then
            setProperty('InterlopeGray.y',-50)
        end
    end
end
function onGameOverStart()
    onInterlope = true
    setProperty('boyfriend.visible',false)
    addLuaSprite('InterlopeAmeliaGO',true)
    addLuaSprite('InterlopeGray',true)
    addLuaSprite('InterlopeConnection',true)
    addLuaSprite('InterlopeRetry',true)
    addLuaSprite('InterlopeNoise',true)
    runTimer('InterlopeNoiseBye',0.8)
end
function onGameOverConfirm(retry)
    if retry then
        runTimer('InterlopeCamBye',1)
        objectPlayAnimation('InterlopeConnection','retry',false)
        removeLuaSprite('InterlopeRetry',true)
    end
end
function onTimerCompleted(tag)
    if tag == 'InterlopeNoiseBye' then
        doTweenAlpha('InterlopeNoiseAlpha','InterlopeNoise',0,1,'linear')
        doTweenAlpha('AmeliaGameOver','InterlopeAmeliaGO',0,2,'linear')
        objectPlayAnimation('InterlopeRetry','retry',true)
        runTimer('retryLoopAnim',2.1)
    elseif tag == 'retryLoopAnim' then
        objectPlayAnimation('InterlopeRetry','retry-loop',true)
    elseif tag == 'InterlopeCamBye' then
        restarting = true
    end
end