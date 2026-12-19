load_script_libraries()

local battle=generated_battle:new(false,false,false,nil,false)
local escort=battle:get_army(battle:get_non_player_alliance_num(),"interception_enemy")
escort:attack_on_message("battle_started")
