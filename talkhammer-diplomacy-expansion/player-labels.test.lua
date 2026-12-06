-- Regression: game localization wins over cached English labels; unresolved keys stay private.
local labels=dofile('player-labels.lua').new({language=function() return 'ru' end,
 world={leader_name=function(k) if k=='morathi' then return 'Морати' end end,name_of=function(k) return k end},
 ruler={label_for=function() return 'Crone Hellebron' end},
 localise=function(k) if k=='factions_screen_name_hellebron' then return 'Хар Ганет' end;return k end})
assert(labels.name('morathi')=='Морати','Use localized game leader rather than cached English identity')
assert(labels.name('hellebron')=='Хар Ганет','Use localized faction when leader localization is unavailable')
assert(labels.name('wh2_main_def_unknown')=='Неизвестный правитель','Never expose an unresolved internal key')
assert(labels.faction('wh2_main_def_unknown')=='Неизвестная фракция')
assert(labels.short_name('morathi')=='Морати')
local compact=dofile('player-labels.lua').new({language=function() return 'ru' end,
 world={leader_name=function(k) return k=='a' and 'Эльспет фон Дракен' or 'Верховная царица Халида' end}})
assert(compact.short_name('a')=='Эльспет' and compact.short_name('b')=='Халида')
assert(compact.name('b')=='Верховная царица Халида','Compact list labels must not alter full identities')
-- The game's native string matcher is not our UTF-8 validator. In particular,
-- never hand it a pattern containing isolated UTF-8 lead/continuation bytes.
local native_find=string.find
local calls=0
string.find=function(value,pattern,...)
    for i=1,#value do if string.byte(value,i)>127 then calls=calls+1;return nil end end
    for i=1,#pattern do if string.byte(pattern,i)>127 then calls=calls+1;return nil end end
    return native_find(value,pattern,...)
end
local ok,why=pcall(function()
    assert(labels.name('morathi')=='Морати','Localized names must work without native Unicode pattern matching')
    assert(labels.name('hellebron')=='Хар Ганет')
    assert(calls==0,'Do not call native find for Unicode labels or malformed UTF-8 patterns')
end)
string.find=native_find
assert(ok,why)
print('Localized player labels passed')
