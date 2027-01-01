local curState = 0
local errorAnimado = true -- se lee de Visuals > Animated 404 Screen

function onCreate()
    -- Variables de rutas específicas para el stage corrupted
    local stagePath = 'hazard/qt-port/stage-corrupted/'
    local gasPath = stagePath .. 'Gas_Release'
    errorAnimado = getPropertyFromClass('backend.ClientPrefs', 'data.error404Anim') ~= false

    -- 1. FONDO Y SUELO BASE
    makeLuaSprite('streetBG', stagePath .. 'streetBack', -750, -145)
    addLuaSprite('streetBG', false)

    makeLuaSprite('streetGround', stagePath .. 'streetFront', -820, 720)
    scaleObject('streetGround', 1.15, 1.15)
    addLuaSprite('streetGround', false)

    -- 2. CAPAS DE ERROR (Optimizadas: invisibles hasta ser necesarias)
    makeLuaSprite('streetBackError', stagePath .. 'streetBackError', -750, -145)
    setProperty('streetBackError.visible', false)
    addLuaSprite('streetBackError', false)

    if errorAnimado then
        -- Error 404 animado (spritesheet compartido): frames de 1280x720.
        -- Escala 1.15 y ancla a pantalla (scrollFactor 0) para que se vea el cuadro completo.
        makeAnimatedLuaSprite('streetError', 'hazard/qt-port/stage/error404', -96, -54)
        addAnimationByPrefix('streetError', 'error404', 'error404', 30, true)
        scaleObject('streetError', 1.15, 1.15)
        setScrollFactor('streetError', 0, 0)
        setProperty('streetError.antialiasing', false)
        setProperty('streetError.visible', false)
        addLuaSprite('streetError', false)
    else
        -- Error 404 normal (imagen estatica del stage corrupted)
        makeLuaSprite('streetError', stagePath .. 'streetError', -750, -145)
        setScrollFactor('streetError', 0.95, 0.95)
        setProperty('streetError.antialiasing', false)
        setProperty('streetError.visible', false)
        addLuaSprite('streetError', false)
    end

    makeLuaSprite('streetFrontError', stagePath .. 'streetFrontError', -820, 710)
    scaleObject('streetFrontError', 1.15, 1.15)
    setProperty('streetFrontError.visible', false)
    addLuaSprite('streetFrontError', false)

    -- 3. GAS RELEASE (mismo acomodo que en los otros stages de calle)
    for _, g in ipairs({{'gasLeft', -880, -31}, {'gasRight', 920, 31}}) do
        local tag = g[1]
        makeAnimatedLuaSprite(tag, gasPath, g[2], -100)
        addAnimationByPrefix(tag, 'release', 'Gas_Release', 24, false)
        scaleObject(tag, 2.5, 2.5)
        setProperty(tag .. '.offset.x', 0)
        setProperty(tag .. '.offset.y', 0)
        setProperty(tag .. '.visible', false)
        setScrollFactor(tag, 0, 0)
        setProperty(tag .. '.angle', g[3])
        addLuaSprite(tag, true)
    end

    -- 4. TV (Ruta compartida con el stage normal)
    makeAnimatedLuaSprite('streetTv', 'hazard/qt-port/stage/TV_V5', -62, 540)
    addAnimationByPrefix('streetTv', 'idle', 'TV_Idle', 24, true)
    addAnimationByPrefix('streetTv', 'alert', 'TV_Attention', 24, true)
    addAnimationByPrefix('streetTv', '404', 'TV_Bluescreen', 24, true)
    setScrollFactor('streetTv', 0.9, 0.9)
    scaleObject('streetTv', 1.2, 1.2)
    addLuaSprite('streetTv', false)
    playAnim('streetTv', 'idle')
end

function onEvent(name, v1, v2)
    if name == 'streetBG state' then
        curState = tonumber(v1) or 0
        updateCorruptedStage()
    elseif name == 'Play Gas' or name == 'Gas Effect' then
        triggerGas()
    end
end

function updateCorruptedStage()
    -- Gestión de visibilidad (Reduce carga en GPU)
    setProperty('streetBG.visible', (curState == 0))
    setProperty('streetBackError.visible', (curState == 1))
    setProperty('streetError.visible', (curState == 2))
    setProperty('streetFrontError.visible', (curState == 2))
    setProperty('streetGround.visible', (curState ~= 2))

    playAnim('streetTv', ({[0] = 'idle', [1] = 'alert', [2] = '404'})[curState] or 'idle', true)
    if curState == 2 then
        if errorAnimado then playAnim('streetError', 'error404', true) end
        triggerGas()
    end
end

function triggerGas()
    for _, tag in ipairs({'gasLeft', 'gasRight'}) do
        setProperty(tag .. '.visible', true)
        playAnim(tag, 'release', true)
    end
end

function onUpdate(elapsed)
    -- Auto-limpieza del gas para liberar memoria
    if getProperty('gasLeft.animation.curAnim.finished') and getProperty('gasLeft.visible') then
        setProperty('gasLeft.visible', false)
        setProperty('gasRight.visible', false)
    end

    -- Efecto de parpadeo suave para el estado 1 (PC Style)
    if curState == 1 then
        local flicker = 0.85 + (math.sin(getSongPosition() / 150) * 0.15)
        setProperty('streetBackError.alpha', flicker)
    end
end
