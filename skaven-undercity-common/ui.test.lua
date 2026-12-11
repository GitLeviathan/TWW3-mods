-- Native Find returns a component pointer; UIComponent wraps it. The stock helper
-- rejects parents through a global string-based predicate before invoking Find.
local stock_errors={}
local global_bad=true
local child={valid=true}
local leaf={valid=true}
local root={valid=true}
local parent={valid=true}
local function component(value)
 value.IsValid=function(self)return self.valid end
 value.Find=function(self,name,recursive)
  assert(recursive==false,'Use the same native Find contract as lib_common')
  if not self.valid then error('stale native parent') end
  if self.explodes then error('native Find unavailable') end
  local found=(self.children or {})[name]
  return found and {component=found} or nil
 end
 return setmetatable(value,{__tostring=function()return 'UIComponent (0000000012345678)'end})
end
for _,v in ipairs({root,parent,child,leaf})do component(v)end
root.children={outside=leaf};parent.children={child=child};child.children={leaf=leaf}
local env=setmetatable({},{__index=_G})
env.UIComponent=function(pointer)assert(pointer.component,'Expected Pointer<Component>');return pointer.component end
env.core={get_ui_root=function()return root end}
-- lib_types.lua: the same predicate is globally resolved by lib_common.
env.is_uicomponent=function(value)return not global_bad and string.sub(tostring(value),1,12)=='UIComponent ' end
env.find_single_uicomponent=function(p,name)
 if not env.is_uicomponent(p)then stock_errors[#stock_errors+1]='not a ui component';return false end
 local pointer=p:Find(name,false);if not pointer then return false end;return env.UIComponent(pointer)
end
env.find_uicomponent=function(p,...)
 if not env.is_uicomponent(p)then return env.find_single_uicomponent(env.core:get_ui_root(),p)end
 for _,name in ipairs({...})do p=env.find_single_uicomponent(p,name);if not p then return false end end;return p
end
assert(not env.find_uicomponent(parent,'child') and #stock_errors==1,'Reproduce the stock global rejection of a real native parent')
local undercity=setfenv(assert(loadfile('undercity.lua')),env)()
assert(undercity.find_ui(parent,'child','leaf')==leaf,'Bypass only the fragile Lua predicate; retain native pointer wrapping')
assert(undercity.find_ui(parent,'outside')==nil,'Never search the global root for a missing descendant')
assert(undercity.find_ui(nil,'child')==nil,'Nil parents must not resolve against the root')
assert(undercity.find_ui(parent,'child',nil,'leaf')==nil,'Nil path parts must not silently return a partial path')
parent.valid=false
local result,reason=undercity.find_ui(parent,'child');assert(not result and reason=='invalid_parent','Detect an actual stale parent')
parent.valid=true;parent.explodes=true
result,reason=undercity.find_ui(parent,'child');assert(not result and reason:find('find_failed',1,true),'Native Find failures must remain distinguishable from absent children')
parent.explodes=false;global_bad=false
assert(env.find_uicomponent(parent,'child')==child,'The original global helpers remain unchanged')
print('Skaven UI lookup: native pointer contract, fragile global predicate, missing and stale parents passed')
