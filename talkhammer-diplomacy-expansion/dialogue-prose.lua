local prose={}
function prose.clean(text)
    if type(text)~='string' then return text end
    return (text:gsub('→','; '):gsub('↔',' / '):gsub('%s+%-%>%s+','; '))
end
function prose.install(ui)
    local show=ui.show
    if show then ui.show=function(text,title,...) return show(prose.clean(text),prose.clean(title),...) end end
end
return prose
