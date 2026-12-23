local activo = false
local listo = false
local FUERZA = 1.8  -- glitch durante el bluescreen
local RESTO = 0.50   -- glitch leve despues
local AZUL = 0.37    -- tinte azul durante el bluescreen

function onCreatePost()
    if not shadersEnabled then return end

    initLuaShader('bsod')
    addHaxeLibrary('ShaderFilter', 'openfl.filters')
    runHaxeCode([[
        var bsod = game.createRuntimeShader('bsod');
        bsod.setFloat('iTime', 0);
        bsod.setFloat('intensity', 0);
        bsod.setFloat('tinte', 0);

        function bsodOn(fuerza:Float, azul:Float) {
            bsod.setFloat('tinte', azul);
            bsod.setFloat('intensity', fuerza);
            game.camGame.filters = [new ShaderFilter(bsod)];
            game.camHUD.filters = [new ShaderFilter(bsod)];
        }
        function bsodTime(t:Float) {
            bsod.setFloat('iTime', t);
        }
    ]])
    listo = true
end

function onUpdatePost(elapsed)
    if not listo then return end

    local error = getProperty('streetError.visible') == true

    if error ~= activo then
        activo = error
        if activo then
            runHaxeFunction('bsodOn', {FUERZA, AZUL})
        else
            runHaxeFunction('bsodOn', {RESTO, 0}) -- leve y sin azul
        end
    end

    runHaxeFunction('bsodTime', {getSongPosition() / 1000})
end
