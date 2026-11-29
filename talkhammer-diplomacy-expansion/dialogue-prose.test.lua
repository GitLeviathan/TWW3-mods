local prose=dofile('dialogue-prose.lua')
local seen
local ui={show=function(...) seen={...}; return 'shown' end}
function ui.render_history() return ui.show(table.concat(ui.lines,'\n'),ui.speaker) end
function ui.show_history(header,lines,speaker)
    ui.lines,ui.speaker=lines,speaker; ui.render_history(); return 'history'
end
prose.install(ui)
local original={'A → B','C ↔ D','gift: town -> faction'}
assert(ui.show_history('A → B',original,'Speaker')=='history')
assert(not seen[1]:find('→',1,true) and not seen[1]:find('↔',1,true))
assert(not seen[1]:find('->',1,true) and seen[2]=='Speaker')
assert(ui.lines==original,'Live history must retain its identity for thinking and scrolling updates')
original[2]='Live update'; ui.render_history(); assert(seen[1]:find('Live update',1,true))
assert(original[1]=='A → B','Stored messages and legacy command syntax must remain intact')
assert(ui.show('A → B','Title')=='shown' and not seen[1]:find('→',1,true))
print('Diplomatic prose: arrow-free rendering preserves original history and returns')
