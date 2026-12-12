$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert($Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
function Component($Xml, [string]$Id) { $Xml.SelectSingleNode("/layout/components/*[@id='$Id']") }
function Visibility($Component) { $Component.SelectSingleNode('callbackwithcontextlist/callback_with_context[@callback_id="ContextVisibilitySetter"]') }

& node (Join-Path $PSScriptRoot 'build.mjs')
Assert ($LASTEXITCODE -eq 0) 'Build failed'
$bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'changeling_cult_tracker.pack'))
Assert ([Text.Encoding]::ASCII.GetString($bytes, 0, 4) -eq 'PFH5') 'Invalid pack header'
$count = [BitConverter]::ToUInt32($bytes, 16)
$cursor = 28
$offset = 28 + [BitConverter]::ToUInt32($bytes, 20)
$entries = @{}
for ($i = 0; $i -lt $count; $i++) {
    $size = [BitConverter]::ToUInt32($bytes, $cursor)
    Assert ($bytes[$cursor + 4] -eq 0) 'Unexpected compressed output entry'
    $end = $cursor + 5
    while ($bytes[$end] -ne 0) { $end++ }
    $name = [Text.Encoding]::UTF8.GetString($bytes, $cursor + 5, $end - $cursor - 5)
    Assert (-not $entries.ContainsKey($name)) "Duplicate pack entry $name"
    $entries[$name] = [Text.Encoding]::UTF8.GetString($bytes, $offset, $size)
    $cursor = $end + 1
    $offset += $size
}
Assert ($offset -eq $bytes.Length) 'Pack contains trailing or truncated entry data'
Assert ($entries.Count -eq 4) 'Expected script, city bar, province list and mode button'
$modePath = 'ui\campaign ui\changeling_cult_tracker\map_mode.twui.xml'
Assert ($entries.ContainsKey($modePath)) 'Mode button layout is missing from pack'
[xml]$mode = $entries[$modePath]
[xml]$city = $entries['ui\campaign ui\city_info_bar.twui.xml']
[xml]$province = $entries['ui\campaign ui\dropdown_regions.twui.xml']
$root = Component $mode 'changeling_cult_tracker_map_mode'
Assert ($null -ne $root) 'Wrong mode button root id'
Assert ($null -ne $mode.SelectSingleNode('/layout/hierarchy/root/changeling_cult_tracker_map_mode')) 'Mode button must use native factory root wrapper'
$factoryRoot = Component $mode 'root'
Assert ($factoryRoot.states.FirstChild.width -eq '1600' -and $factoryRoot.states.FirstChild.height -eq '900') 'Native factory root dimensions differ'
foreach ($state in $root.states.ChildNodes) {
    Assert ($state.width -eq '44' -and $state.height -eq '44') 'Button state dimensions changed'
}
foreach ($id in @('glyph_present', 'glyph_missing')) {
    $glyph = Component $mode $id
    Assert ($glyph.offset -eq '9.00,6.00') "$id glyph alignment differs"
    Assert ($glyph.states.FirstChild.width -eq '26' -and $glyph.states.FirstChild.height -eq '26') "$id glyph was stretched"
}
$missingGlyph = Component $mode 'glyph_missing'
Assert ($missingGlyph.states.FirstChild.shader_name -eq 'set_greyscale_t0') 'Missing glyph must use native gray shader'
Assert ($missingGlyph.states.FirstChild.shadervars -eq '1.00,1.00,0.00,0.00') 'Missing glyph must retain full brightness rather than disabled dimming'
Assert ($mode.SelectNodes('/layout/components/*[starts-with(@id,"glyph_all")]').Count -eq 0) 'The retired both-mode must have no artwork or clip components'
Assert ($mode.SelectNodes('//component_image[not(starts-with(@imagepath,"ui/skins/"))]').Count -eq 0) 'Mode button uses nonnative image asset'
$holder = $city.SelectSingleNode('/layout/hierarchy//icon_holder')
$foreign = $holder.SelectSingleNode('foreign_slot_holder')
Assert ($foreign.NextSibling.Name -eq 'changeling_cult_missing') 'Missing marker must follow foreign holder as a sibling'
$cult = $foreign.SelectSingleNode('wh3_dae_trickster_cult_building')
Assert ($cult.ChildNodes[0].Name -eq 'smoke_particle_emitter' -and $cult.ChildNodes[1].Name -eq 'icon') 'Native foreign-slot child contract changed'
Assert ($cult.ChildNodes[0].FirstChild.Name -eq 'template_particle') 'Native smoke particle template lost'
$missing = Component $city 'changeling_cult_missing'
Assert ($missing.states.FirstChild.width -eq '40' -and $missing.states.FirstChild.height -eq '40') 'Missing marker dimensions differ from native icon'
Assert ($missing.componentimages.FirstChild.imagepath -eq 'ui/skins/wh3_dlc24_tze_the_deceivers/wh3_dae_cult_building.png') 'Missing marker uses wrong cult image'
Assert ($missing.states.FirstChild.shader_name -eq 'set_greyscale_t0' -and $missing.states.FirstChild.shadervars -eq '1.00,1.00,0.00,0.00') 'Missing marker must use full-bright native gray shader'
$missingVisibility = Visibility $missing
Assert ($missingVisibility.context_function_id.Contains('changeling_cult_tracker_missing_') -and $missingVisibility.context_function_id.Contains('RegionRecordKey')) 'Missing marker must depend on per-region published status'
Assert ($missingVisibility.context_function_id.Contains('"missing"') -and -not $missingVisibility.context_function_id.Contains('"all"')) 'Missing marker must be limited to the missing-only mode'
foreach ($guid in @('40B475B7-BE32-4A30-A4669DBEB6EA4065', 'E4822C10-7491-4EA0-BC21EB74F655A90A')) {
    $native = $city.SelectSingleNode("/layout/components/*[@this='$guid']")
    if($guid -eq '40B475B7-BE32-4A30-A4669DBEB6EA4065'){
        $visible=$native.SelectSingleNode('callbackwithcontextlist/callback_with_context[@callback_id="ContextOpacitySetter"]')
        Assert ($null -ne $visible) 'Native icon must use opacity, independent of engine-owned visibility'
        Assert ($null -ne $visible.SelectSingleNode('child_m_user_properties/property[@name="all_states"]')) 'Opacity must hide every native icon state, including discovered alerts'
    }else{$visible = Visibility $native}
    Assert ($null -ne $visible -and $visible.context_function_id.Contains('!= "missing"') -and $visible.context_function_id.Contains('PlayersFaction.FactionRecordContext.Key !=')) 'Native blue icon/smoke must be hidden only for deceivers missing mode'
    $events=@($visible.child_m_user_properties.property | ForEach-Object { $_.value })
    Assert ($events -contains 'ScriptObjectValueUpdatedchangeling_cult_tracker_map_mode') 'Cross-context native visibility must subscribe to the keyed map-mode event'
}
$smoke = $city.SelectSingleNode('/layout/components/*[@this="E4822C10-7491-4EA0-BC21EB74F655A90A"]')
Assert ($smoke.SelectNodes('callbackwithcontextlist/callback_with_context[@callback_id="LineParticleEmitter"]').Count -eq 1) 'Native smoke emitter callback lost'
Assert ((Visibility (Component $city 'changeling_cult_target_count')).context_function_id.Contains('!= "missing"')) 'City count must disappear in missing mode'
foreach ($badge in $province.SelectNodes('/layout/components/changeling_cult_province_count')) {
    Assert (-not (Visibility $badge).context_function_id.Contains('map_mode')) 'Province badge must not depend on map mode'
    foreach($callback in $badge.callbackwithcontextlist.ChildNodes){
        $events=@($callback.child_m_user_properties.property | ForEach-Object { $_.value })
        Assert ($events -contains 'ScriptObjectValueUpdatedchangeling_cult_tracker_revision') 'Province callbacks must receive the keyed data revision event'
    }
}
$missingEvents=@($missingVisibility.child_m_user_properties.property | ForEach-Object { $_.value })
Assert ($missingEvents -contains 'ScriptObjectValueUpdatedchangeling_cult_tracker_map_mode' -and $missingEvents -contains 'ScriptObjectValueUpdatedchangeling_cult_tracker_revision') 'Missing-marker visibility must follow keyed mode and data events'
$schematicLink = $city.SelectSingleNode('/layout/hierarchy//schematic_1_zoom/icons_list/changeling_cult_missing_schematic')
Assert ($null -ne $schematicLink) 'Global map must include a gray marker in its native schematic icon list'
$schematicMissing = Component $city 'changeling_cult_missing_schematic'
Assert ($null -ne $schematicMissing -and $schematicLink.this -eq $schematicMissing.this) 'Schematic marker reference must resolve to its own definition'
Assert ($schematicMissing.this -ne $missing.this) 'Normal and schematic markers must not share identity'
Assert ((Visibility $schematicMissing).OuterXml -eq $missingVisibility.OuterXml) 'Both zooms must use the same settlement absence/mode predicate and notifications'
Assert ($schematicMissing.states.FirstChild.width -eq '40' -and $schematicMissing.states.FirstChild.height -eq '40') 'Schematic marker must retain the accepted icon dimensions'
Assert ($schematicMissing.componentimages.FirstChild.imagepath -eq $missing.componentimages.FirstChild.imagepath -and $schematicMissing.states.FirstChild.shader_name -eq 'set_greyscale_t0' -and $schematicMissing.states.FirstChild.shadervars -eq '1.00,1.00,0.00,0.00') 'Schematic marker must retain the accepted full-bright gray artwork'
foreach ($marker in @($missing, $schematicMissing)) {
    Assert (-not $marker.HasAttribute('componentleveltooltip')) 'Missing markers must not freeze a Russian tooltip in XML'
    $tooltip = $marker.SelectSingleNode('callbackwithcontextlist/callback_with_context[@callback_id="ContextTooltipSetter"]')
    Assert ($null -ne $tooltip -and $tooltip.context_function_id -eq 'ScriptObjectContext("changeling_cult_tracker_missing_tooltip").StringValue') 'Both map zooms must render the runtime-localized missing-cult tooltip'
    Assert ($tooltip.child_m_user_properties.property.value -eq 'ScriptObjectValueUpdatedchangeling_cult_tracker_missing_tooltip') 'Missing tooltip must update when language localization becomes available'
}
$definitionGuids = @($city.SelectNodes('/layout/components//@this') | ForEach-Object { $_.Value })
Assert (@($definitionGuids | Group-Object | Where-Object Count -gt 1).Count -eq 0) 'Packed city layout must not reuse component/state/image identities'
$cityBadge=Component $city 'changeling_cult_target_count'
foreach($callback in $cityBadge.callbackwithcontextlist.ChildNodes){
    $events=@($callback.child_m_user_properties.property | ForEach-Object { $_.value })
    Assert ($events -contains 'ScriptObjectValueUpdatedchangeling_cult_tracker_revision') 'City badge callbacks must receive the keyed data revision event'
}
Write-Output 'PASS: parsed all pack XML; native hierarchy, markers, mode button and province isolation verified'
