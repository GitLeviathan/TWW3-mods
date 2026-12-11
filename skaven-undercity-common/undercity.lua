local undercity={}
undercity.sets={
 wh2_dlc12_slot_set_underempire='wh2_dlc12_underempire',
 wh2_dlc12_slot_set_underempire_unique='wh2_dlc12_underempire_laboratory',
 wh3_dlc29_slot_set_underempire_scruten_startpos='wh2_dlc12_underempire',
}
function undercity.player()
 local key=cm:get_local_faction_name(true)
 if not key then return end
 local faction=cm:get_faction(key)
 if faction and not faction:is_null_interface() and faction:culture()=='wh2_main_skv_skaven' then return faction end
end
function undercity.is_city(manager,faction_key)
 if not manager then return false end
 local template=undercity.sets[manager:slot_set_key()]
 if not template then return false end
 faction_key=faction_key or cm:get_local_faction_name(true)
 if manager:faction():name()~=faction_key then return false end
 local slots=manager:slots()
 for i=0,slots:num_items()-1 do if slots:item_at(i):template_key()==template then return true end end
 return false
end
function undercity.targets(region,faction_key)
 local targets={}
 local neighbors=region:adjacent_region_list()
 for i=0,neighbors:num_items()-1 do
  local neighbor=neighbors:item_at(i)
  local owner=neighbor:owning_faction()
  if not neighbor:is_abandoned() and not owner:is_null_interface() and owner:name()~=faction_key
    and neighbor:foreign_slot_manager_for_faction(faction_key):is_null_interface() then
   targets[#targets+1]=neighbor
  end
 end
 return targets
end
return undercity
