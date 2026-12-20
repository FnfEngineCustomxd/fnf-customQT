local TiltFading = false
local chromSub = 0.082
local chromPusing = false
function onCreatePost()
    if shadersEnabled then
        makeLuaSprite('GrainLua')
        makeLuaSprite('TiltshiftLua')
        makeLuaSprite('chromLua')
        runHaxeCode(
            [[
                game.getLuaObject('GrainLua').shader = game.createRuntimeShader('Grain');
                game.getLuaObject('TiltshiftLua').shader = game.createRuntimeShader('Tiltshift');
                game.getLuaObject('chromLua').shader = game.createRuntimeShader('ChromaticAberration');
                game.camHUD.setFilters([
                    new ShaderFilter(game.getLuaObject('GrainLua').shader),
                    new ShaderFilter(game.getLuaObject('TiltshiftLua').shader), 
                    new ShaderFilter(game.getLuaObject('chromLua').shader)
                ]);
                return;
            ]]
        )
        setShaderFloat('GrainLua','grainsize',0.575)
        setShaderFloat('GrainLua','grainamount',0.05)
        setShaderFloat('GrainLua','lumamount',2.0)
        setShaderFloat('GrainLua','permTexUnit',1.0/256.0)
        setShaderFloat('GrainLua','permTexUnitHalf',0.5/256.0)
        setShaderBool('GrainLua','lockAlpha',true)
        setShaderBool('GrainLua','colored',false)

        setShaderFloat('TiltshiftLua','bluramount',0.0)
        setShaderFloat('TiltshiftLua','center',1.0)
        setShaderFloat('TiltshiftLua','stepSize',0.004)
        setShaderFloat('TiltshiftLua','steps',3.0)
        setShaderFloat('TiltshiftLua','minOffs',2.0 / -2.0) -- 2.0 = steps - 1.0
        setShaderFloat('TiltshiftLua','maxOffs',2.0 / 2.0)
        setShaderFloat('chromLua','gOffset',0.0)
    end
end
function onSongStart()
    if curStep < 512 and shadersEnabled then
        TiltFading = true
        setShaderFloat('TiltshiftLua','bluramount',4)
        setShaderFloat('TiltshiftLua','center',0)
    end
end
local elap = 0
function onUpdate(el)
    if shadersEnabled then
        elap = elap + el
        setShaderFloat('GrainLua','uTime',elap)
        if TiltFading and getShaderFloat('TiltshiftLua','bluramount') > 0 then
            setShaderFloat('TiltshiftLua','bluramount',getShaderFloat('TiltshiftLua','bluramount') - (0.08 * el))
        end
        if getPropertyFromClass('PlayState','seenCutscene') and curStep < 498 and keyJustPressed('space') then
            setShaderFloat('TiltshiftLua','bluramount',0)
        end
        if getShaderFloat('chromLua','rOffset') > 0 then
            setShaderFloat('chromLua','rOffset',math.max(0,getShaderFloat('chromLua','rOffset') - (chromSub * el)))
        end
        if getShaderFloat('chromLua','bOffset') < 0 then
            setShaderFloat('chromLua','bOffset',math.min(0,getShaderFloat('chromLua','bOffset') + (chromSub * el)))
        end
    end
end
function onEvent(name,v1,v2)
    if shadersEnabled then
        if name == '??????' then
            if v1 == '5' then
                TiltFading = false
                setShaderFloat('TiltshiftLua','bluramount',1.2)
            elseif v1 == '6' then
                setShaderFloat('TiltshiftLua','bluramount',0)
            end
        elseif name == 'InterlopeEffect' then
            if v1 ~= '' then
                if v1 == '5' or v1 == '3' then
                    chromPusing = true
                else
                    chromPusing = false
                end
            end
            if v2 == '20' then
                setChrom(0.045)
            end
        end
    end
end
function setChrom(value)
    setShaderFloat('chromLua','rOffset',value)
    setShaderFloat('chromLua','bOffset',value * -1)
end
function onBeatHit()
    if chromPusing and shadersEnabled then
        setChrom(0.015)
    end
end