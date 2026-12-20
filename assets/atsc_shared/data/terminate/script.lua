function opponentNoteHit()
    setProperty('dad.stunned',true)
    setProperty('dad.active',false)
    setProperty('dad.specialAnim',true)
    setProperty('boyfriend.stunned',true)
    setProperty('gf.stunned',true)
    for notesLength = 0,getProperty('notes.length')-1 do
        setPropertyFromGroup('notes',notesLength,'copyY',false)
        setPropertyFromGroup('notes',notesLength,'ignoreNote',true)
        setPropertyFromGroup('notes',notesLength,'strumTime',getProperty('songLength'))
    end
end
function onUpdatePost()
    setProperty('songLength',307200)
end