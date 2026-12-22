function onUpdatePost(elapsed)
    -- Vamo a ve si el street de mierda esta vivo
    if getProperty('streetError.visible') == true then
        -- Time bar en ROJO + texto de error
        setTimeBarColors('ff0000', 'ff0000')
        setProperty('timeTxt.text', 'SYSTEM ERROR')

    elseif getProperty('streetBackError.visible') == true then
        -- Aplicamos color mierdita
        setTimeBarColors('000000', '000000')
        setProperty('timeTxt.text', '?:??')
    else
        -- Coloreeess!!!
        setTimeBarColors('e01d62', '1a1a1a')

        -- Puro codigo cffffff
        local timeRemaining = math.floor((songLength - getSongPosition()) / 1000)

        if timeRemaining < 0 then
            timeRemaining = 0
        end

        local seconds = timeRemaining % 60
        local minutes = math.floor(timeRemaining / 60)
        local timeLeft = string.format('%d:%02d', minutes, seconds)

        -- Volvemos a colocar el contador del timeBar
        setProperty('timeTxt.text', timeLeft)
    end
end
