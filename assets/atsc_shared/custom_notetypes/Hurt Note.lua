local noteOpacity = 50

function onCreate()
    for i = 0, getProperty('unspawnNotes.length') - 1 do
        if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Hurt Note' then
            -- el enemigo no la toca (y bot/misses la ignoran)
            setPropertyFromGroup('unspawnNotes', i, 'ignoreNote', true)
            setPropertyFromGroup('unspawnNotes', i, 'alpha', noteOpacity / 100)
        end
    end
end

function onUpdatePost()
    for i = 0, getProperty('notes.length') - 1 do
        if getPropertyFromGroup('notes', i, 'noteType') == 'Hurt Note' then
            setPropertyFromGroup('notes', i, 'alpha', noteOpacity / 100)
        end
    end
end
