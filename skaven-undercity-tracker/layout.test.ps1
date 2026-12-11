$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
function Assert($test,$message){if(-not $test){throw $message}}
$repo=Split-Path $PSScriptRoot
& node (Join-Path $repo 'changeling-cult-tracker/build.mjs')
Assert ($LASTEXITCODE -eq 0) 'Cult build failed'
& node (Join-Path $PSScriptRoot 'build.mjs')
Assert ($LASTEXITCODE -eq 0) 'Skaven build failed'
function Entries($path){
 $bytes=[IO.File]::ReadAllBytes($path);$p=28;$o=28+[BitConverter]::ToUInt32($bytes,20);$entries=@{}
 for($i=0;$i -lt [BitConverter]::ToUInt32($bytes,16);$i++){
  $n=[BitConverter]::ToUInt32($bytes,$p);$end=$p+5;while($bytes[$end] -ne 0){$end++}
  $key=[Text.Encoding]::UTF8.GetString($bytes,$p+5,$end-$p-5);$entries[$key]=[Text.Encoding]::UTF8.GetString($bytes,$o,$n);$o+=$n;$p=$end+1
 };return $entries
}
$cult=Entries (Join-Path $repo 'changeling-cult-tracker/changeling_cult_tracker.pack')
$skaven=Entries (Join-Path $PSScriptRoot 'skaven_undercity_tracker.pack')
foreach($path in @('ui\campaign ui\city_info_bar.twui.xml','ui\campaign ui\dropdown_regions.twui.xml')){
 Assert ($cult[$path] -ceq $skaven[$path]) "Both trackers must have identical $path"
 [xml]$xml=$skaven[$path]
 $ids=@($xml.SelectNodes('/layout/components//@this')|ForEach-Object {$_.Value})
 Assert (@($ids|Group-Object|Where-Object Count -gt 1).Count -eq 0) "Unique definitions in $path"
 foreach($ref in $xml.SelectNodes('/layout/hierarchy//@this')){Assert ($ids -contains $ref.Value) "Missing definition $($ref.Value)"}
}
[xml]$city=$skaven['ui\campaign ui\city_info_bar.twui.xml']
foreach($suffix in @('','_schematic')){
 foreach($kind in @('present','missing')){
  $id="skaven_undercity_$kind$suffix"
  $component=$city.SelectSingleNode("/layout/components/*[@id='$id']")
  Assert ($null -ne $component) "Missing $id"
  $visibility=$component.SelectSingleNode('callbackwithcontextlist/callback_with_context[@callback_id="ContextVisibilitySetter"]')
  Assert ($visibility.context_function_id.Contains('skaven_undercity_tracker_enabled') -and $visibility.context_function_id.Contains('skaven_undercity_tracker_map_mode')) 'Skaven-only mode predicate required'
  Assert ($visibility.OuterXml.Contains('ScriptObjectValueUpdatedskaven_undercity_tracker_revision')) 'Keyed updates required'
  if($suffix){Assert ($null -ne $city.SelectSingleNode("/layout/hierarchy//schematic_1_zoom/icons_list/$id")) 'Missing schematic link'}
 }
}
$absent=$city.SelectSingleNode('/layout/components/*[@id="skaven_undercity_missing"]')
Assert ($null -eq $absent.SelectSingleNode('callbackwithcontextlist/callback_with_context[@callback_id="ContextTooltipSetter"]')) 'Missing-city explanation must not be overwritten by an empty source-city tooltip'
[xml]$province=$skaven['ui\campaign ui\dropdown_regions.twui.xml']
Assert ($province.SelectNodes('/layout/components/skaven_undercity_province_count').Count -eq 2) 'Both province rows need a badge'
foreach($badge in $province.SelectNodes('/layout/components/skaven_undercity_province_count')){
 Assert (-not $badge.OuterXml.Contains('map_mode')) 'Province count independent of map mode'
}
Assert ($city.SelectSingleNode('/layout/components/smoke_particle_emitter[@this="BEC98E8D-828A-4B66-9C19EE3F2D0CEC96"]/callbackwithcontextlist/callback_with_context[@callback_id="LineParticleEmitter"]') -ne $null) 'Native Skaven smoke callback preserved'
Assert (-not $skaven['script\campaign\mod\skaven_undercity_tracker.lua'].Contains('require("skaven_undercity_common")')) 'Common rules must be packaged independently'
Assert ($skaven['script\campaign\mod\skaven_undercity_tracker.lua'].Contains('local undercity = (function()')) 'Common uses local closure'
Write-Output 'PASS: identical combined XML, both zooms, own-city gating, standalone common and native callbacks'
