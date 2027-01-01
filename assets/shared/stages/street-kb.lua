local curState = 0
local ultimaTele = -1000 -- para no pisar un streetTV puesto a la vez
local ruta = 'hazard/qt-port/stage/'
local ERROR_FPS = 30 -- fps del spritesheet error404 (1057 frames = ~35s)
local errorAnimado = true -- se lee de Visuals > Animated 404 Screen
local teles = {
    'idle', 'instructions', 'gl', 'alert', 'watch', 'eye', 'error',
    '404', 'drop', 'heart', 'sus', 'eyeLeft', 'eyeRight'
}

local function fondo(tag, imagen, x, y, escala, visible)
    makeLuaSprite(tag, ruta .. imagen, x, y)
    setScrollFactor(tag, 0.95, 0.95)
    if escala ~= 1 then scaleObject(tag, escala, escala) end
    setProperty(tag .. '.visible', visible)
    addLuaSprite(tag, false)
end

local function cancion()
    return (songName:lower():gsub(' ', '-'))
end

local function tele(anim)
    playAnim('streetTv', anim, true)
end

function onCreate()
    errorAnimado = getPropertyFromClass('backend.ClientPrefs', 'data.error404Anim') ~= false
    for _, img in ipairs({'streetBackError', errorAnimado and 'error404' or 'streetError', 'streetFrontError', 'TV_V5', 'Gas_Release'}) do
        precacheImage(ruta .. img)
    end

    -- El orden importa: lo ultimo queda encima
    fondo('streetBG', 'streetBack', -750, -145, 1, true)
    fondo('streetBackError', 'streetBackError', -750, -145, 1, false)

    if errorAnimado then
        -- Error 404 animado: frames de 1280x720. Escala 1.15 y ancla a pantalla
        -- (scrollFactor 0) para que se vea el cuadro completo con el zoom del stage (0.8125).
        makeAnimatedLuaSprite('streetError', ruta .. 'error404', -96, -54)
        addAnimationByPrefix('streetError', 'error404', 'error404', ERROR_FPS, true)
        scaleObject('streetError', 1.15, 1.15)
        setScrollFactor('streetError', 0, 0)
        setProperty('streetError.antialiasing', false)
        setProperty('streetError.visible', false)
        addLuaSprite('streetError', false)
    else
        -- Error 404 normal (imagen estatica, como antes)
        fondo('streetError', 'streetError', -750, -145, 1, false)
        setProperty('streetError.antialiasing', false)
    end

    fondo('streetGround', 'streetFront', -820, 720, 1.15, true)
    fondo('streetFrontError', 'streetFrontError', -820, 710, 1.15, false)

    makeAnimatedLuaSprite('streetTv', ruta .. 'TV_V5', -62, 540)
    local anims = {
        {'idle', 'TV_Idle'}, {'eye', 'TV_brutality'}, {'error', 'TV_Error'},
        {'404', 'TV_Bluescreen'}, {'watch', 'TV_Watchout'}, {'drop', 'TV_Drop'},
        {'sus', 'TV_sus'}, {'instructions', 'TV_Instructions-Normal'},
        {'gl', 'TV_GoodLuck'}
    }
    for _, a in ipairs(anims) do
        addAnimationByPrefix('streetTv', a[1], a[2], 24, true)
    end
    addAnimationByPrefix('streetTv', 'alert', 'TV_Attention', 32, false)
    addAnimationByPrefix('streetTv', 'heart', 'TV_End', 24, false)
    addAnimationByPrefix('streetTv', 'eyeLeft', 'TV_eyeLeft', 24, false)
    addAnimationByPrefix('streetTv', 'eyeRight', 'TV_eyeRight', 24, false)
    setScrollFactor('streetTv', 0.9, 0.9)
    scaleObject('streetTv', 1.2, 1.2)
    addLuaSprite('streetTv', false)
    playAnim('streetTv', 'idle')

    if not lowQuality then
        for _, g in ipairs({{'streetGasLeft', -880, -31}, {'streetGasRight', 920, 31}}) do
            makeAnimatedLuaSprite(g[1], ruta .. 'Gas_Release', g[2], -100)
            addAnimationByPrefix(g[1], 'burst', 'Gas_Release', 38, false)
            addAnimationByPrefix(g[1], 'burstALT', 'Gas_Release', 49, false)
            addAnimationByPrefix(g[1], 'burstFAST', 'Gas_Release', 76, false)
            scaleObject(g[1], 2.5, 2.5)
            -- updateHitbox centra el offset; se regresa a 0 para que el gas quede en las esquinas inferiores
            setProperty(g[1] .. '.offset.x', 0)
            setProperty(g[1] .. '.offset.y', 0)
            setScrollFactor(g[1], 0, 0)
            setProperty(g[1] .. '.angle', g[3])
            setProperty(g[1] .. '.alpha', 0.001)
            addLuaSprite(g[1], true)
        end
    end
end

local function cambiarFondo(estado)
    curState = estado
    setProperty('streetBG.visible', estado == 0)
    setProperty('streetBackError.visible', estado == 1)
    setProperty('streetError.visible', estado == 2)
    setProperty('streetFrontError.visible', estado == 2)
    setProperty('streetGround.visible', estado ~= 2)

    -- La tele acompana al fondo (salvo que el chart ponga otra cosa)
    if getSongPosition() - ultimaTele > 50 then
        tele(({[0] = 'idle', [1] = 'alert', [2] = '404'})[estado] or 'idle')
    end

    if estado == 1 then
        cameraShake('game', 0.005, 0.2)
    elseif estado == 2 then
        if errorAnimado then playAnim('streetError', 'error404', true) end
        cameraShake('game', 0.01, 0.5)
    end
end

local function soltarGas(tipo)
    if lowQuality then return end
    local mapa = {burstfast = 'burstALT', burstalt = 'burstALT', burstfaster = 'burstFAST'}
    local anim = mapa[string.lower(tipo or '')] or 'burst'
    for _, tag in ipairs({'streetGasLeft', 'streetGasRight'}) do
        setProperty(tag .. '.alpha', 0.7)
        playAnim(tag, anim, true)
    end
end

function onUpdate(elapsed)
    if curState == 1 and flashingLights then
        setProperty('streetBackError.alpha', curStep % 2 == 0 and 0.7 or 1)
    end
end

local function zoom(a, b)
    triggerEvent('Add Camera Zoom', a or '0.0075', b or '0.015')
end

function onBeatHit()
    if cancion() ~= 'censory-overload' then return end
    local b = curBeat

    if b >= 80 and b <= 208 then
        if b % 16 == 0 then soltarGas('burst') end
    elseif b >= 304 and b <= 432 then
        zoom()
        if b % 8 == 0 then soltarGas('burstfast') end
    elseif b >= 560 and b <= 688 then
        zoom()
        if b % 4 == 0 then soltarGas('burstfaster') end
    elseif b >= 832 and b <= 960 then
        zoom()
        if b % 4 == 2 then soltarGas('burstfaster') end
    elseif b == 702 then
        soltarGas('burst')
    elseif b == 976 or b == 992 then
        zoom('0.031', '0.062')
    end
end

function onEvent(name, v1, v2)
    local valor = string.lower(v1 or '')

    if name == 'streetBG state' then
        local nombres = {alert = 1, alerta = 1, bsod = 2, ['404'] = 2, bluescreen = 2}
        local estado = nombres[valor] or tonumber(valor) or 0
        if estado < 0 or estado > 2 then estado = 0 end
        if estado ~= curState then cambiarFondo(estado) end

    elseif name == 'streetTV state' then
        local nombres = {bsod = '404', bluescreen = '404', ['404'] = '404', eyeleft = 'eyeLeft', eyeright = 'eyeRight'}
        local anim = nombres[valor] or teles[tonumber(valor) or -1]
        if not anim then
            anim = (valor == '' or valor == '0') and 'idle' or valor
        end
        ultimaTele = getSongPosition()
        tele(anim)

    elseif name == 'Gas Effect' or name == 'Play Gas' then
        soltarGas(v1)
    end
end
