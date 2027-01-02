function onCreate()
    setProperty('skipArrowStartTween',true)
end
function onCreatePost()
    local total = tonumber(getProperty('strumLineNotes.length'))
    total = math.floor(tonumber(total) or 8)
    if total < 8 then total = 8 end
    local y = 25
    if downscroll then
        y = y * -1
    end
    for strumNotes = 0, total - 1 do
        setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',0)
        setPropertyFromGroup('strumLineNotes',strumNotes,'y',getPropertyFromGroup('strumLineNotes',strumNotes,'y') + y)
    end
end
