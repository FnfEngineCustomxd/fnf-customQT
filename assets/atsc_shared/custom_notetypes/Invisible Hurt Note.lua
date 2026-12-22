function onCreate()
    for i = 0, getProperty('unspawnNotes.length') - 1 do
        if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Invisible Hurt Note' then
            setPropertyFromGroup('unspawnNotes', i, 'noteType', 'Hurt Note')
            -- va DESPUÉS de cambiar el tipo: 'Hurt Note' reinicia ignoreNote
            setPropertyFromGroup('unspawnNotes', i, 'ignoreNote', true)
            setPropertyFromGroup('unspawnNotes', i, 'visible', false)
        end
    end
end
