load_script_libraries()

local battle=generated_battle:new(false,false,false,nil,false)
local escort=battle:get_army(battle:get_non_player_alliance_num(),"interception_enemy")
escort:attack_on_message("battle_started")

local objective="codex_epr_interception_defeat_escort"
battle:set_objective_on_message("deployment_started",objective)
battle:get_army(battle:get_player_alliance_num(),1):message_on_victory("codex_epr_interception_victory")
battle:complete_objective_on_message("codex_epr_interception_victory",objective)
