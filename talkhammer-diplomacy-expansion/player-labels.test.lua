-- Regression: game localization wins over cached English labels; unresolved keys stay private.
local labels=dofile('player-labels.lua').new({language=function() return 'ru' end,
 world={leader_name=function(k) if k=='morathi' then return 'Морати' end end,name_of=function(k) return k end},
 ruler={label_for=function() return 'Crone Hellebron' end},
 localise=function(k) if k=='factions_screen_name_hellebron' then return 'Хар Ганет' end;return k end})
assert(labels.name('morathi')=='Морати','Use localized game leader rather than cached English identity')
assert(labels.name('hellebron')=='Хар Ганет','Use localized faction when leader localization is unavailable')
assert(labels.name('wh2_main_def_unknown')=='Неизвестный правитель','Never expose an unresolved internal key')
assert(labels.faction('wh2_main_def_unknown')=='Неизвестная фракция')
print('Localized player labels passed')
