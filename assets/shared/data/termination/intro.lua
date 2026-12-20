function onCreate()
    setProperty('skipArrowStartTween',true)
end
function onCreatePost()
    for strumNotes = 0,7 do
        setPropertyFromGroup('strumLineNotes',strumNotes,'alpha',0)
        local y = 25
        if downscroll then
            y = y * -1
        end
        setPropertyFromGroup('strumLineNotes',strumNotes,'y',getPropertyFromGroup('strumLineNotes',strumNotes,'y') + y)
    end
end