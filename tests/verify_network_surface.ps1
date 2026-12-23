param(
    [string]$Root = ""
)

$ErrorActionPreference = "Stop"
if ($Root -eq "") {
    $Root = Split-Path -Parent $PSScriptRoot
}
$Root = (Resolve-Path -LiteralPath $Root).Path

$script:Failures = 0
$script:Checks = 0

function Read-ProjectFile([string]$RelativePath) {
    $path = Join-Path $Root $RelativePath
    if (-not (Test-Path -LiteralPath $path)) {
        return $null
    }
    return Get-Content -LiteralPath $path -Raw
}

function Check-Contains {
    param(
        [string]$Label,
        [string]$Text,
        [string]$Needle
    )
    $script:Checks += 1
    if ($null -ne $Text -and $Text.Contains($Needle)) {
        Write-Output "PASS $Label"
        return
    }
    $script:Failures += 1
    Write-Output "FAIL $Label (missing: $Needle)"
}

function Check-Regex {
    param(
        [string]$Label,
        [string]$Text,
        [string]$Pattern
    )
    $script:Checks += 1
    if ($null -ne $Text -and [regex]::IsMatch($Text, $Pattern, "Multiline")) {
        Write-Output "PASS $Label"
        return
    }
    $script:Failures += 1
    Write-Output "FAIL $Label (pattern: $Pattern)"
}

function Check-Exists {
    param(
        [string]$Label,
        [string]$RelativePath
    )
    $script:Checks += 1
    if (Test-Path -LiteralPath (Join-Path $Root $RelativePath)) {
        Write-Output "PASS $Label"
        return
    }
    $script:Failures += 1
    Write-Output "FAIL $Label (missing file: $RelativePath)"
}

Write-Output "NETWORK SURFACE CHECK root=$Root"
Write-Output ""

Write-Output "== Files =="
$requiredFiles = @(
    "project.godot",
    "game/scenes/menus/main_menu.tscn",
    "game/scenes/network/network_lobby.tscn",
    "game/scenes/menus/campaign_map.tscn",
    "game/scenes/environment/test_plain.tscn",
    "game/scripts/network/network_manager.gd",
    "game/scripts/network/battle_authority.gd",
    "game/scripts/network/network_lobby.gd",
    "game/scripts/network/main_menu.gd",
    "game/scripts/environment/test_scene_controller.gd",
    "game/scripts/player.gd",
    "game/scripts/enemy.gd",
    "game/scripts/enemy_spawner.gd",
    "game/scripts/objectives/objective_manager.gd",
    "tests/run_pair.ps1",
    "tests/lobby_host.tscn",
    "tests/lobby_client.tscn",
    "tests/combat_host.tscn",
    "tests/combat_client.tscn",
    "tests/reconnect_host.tscn",
    "tests/reconnect_client.tscn"
)
foreach ($file in $requiredFiles) {
    Check-Exists "file:$file" $file
}

Write-Output ""
Write-Output "== Project autoload =="
$project = Read-ProjectFile "project.godot"
Check-Contains "autoload:NetworkManager" $project 'NetworkManager="*res://game/scripts/network/network_manager.gd"'
Check-Contains "autoload:BattleAuthority" $project 'BattleAuthority="*res://game/scripts/network/battle_authority.gd"'
Check-Contains "autoload:CombatEventBus" $project 'CombatEventBus="*res://game/scripts/combat/combat_event_bus.gd"'
Check-Contains "main_scene" $project 'run/main_scene="res://game/scenes/menus/main_menu.tscn"'

Write-Output ""
Write-Output "== Transport =="
$manager = Read-ProjectFile "game/scripts/network/network_manager.gd"
Check-Contains "port:24565" $manager "const DEFAULT_PORT := 24565"
Check-Contains "max_players:4" $manager "const MAX_PLAYERS := 4"
Check-Contains "transport:ENet" $manager "ENetMultiplayerPeer.new()"
Check-Contains "host:create_server" $manager "peer.create_server(port, MAX_PLAYERS)"
Check-Contains "join:create_client" $manager "peer.create_client(address, port)"
Check-Contains "reconnect:5_attempts" $manager "const RECONNECT_MAX_ATTEMPTS := 5"
Check-Contains "reconnect:2_seconds" $manager "const RECONNECT_DELAY_SECONDS := 2.0"
Check-Contains "trace:env" $manager 'OS.get_environment("KAPIAO_NET_TRACE") == "1"'

Write-Output ""
Write-Output "== Lobby / scene flow =="
$lobby = Read-ProjectFile "game/scripts/network/network_lobby.gd"
$lobbyScene = Read-ProjectFile "game/scenes/network/network_lobby.tscn"
$menu = Read-ProjectFile "game/scripts/network/main_menu.gd"
$campaign = Read-ProjectFile "game/scripts/campaign/campaign_map.gd"
Check-Contains "lobby:start_scene" $lobby 'const BATTLE_SCENE_PATH := "res://game/scenes/menus/campaign_map.tscn"'
Check-Contains "lobby:host_only_start" $lobby "if not NetworkManager.is_host:"
Check-Contains "lobby:reconnect_refresh" $lobby "NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)"
Check-Contains "lobby:spawn1" $lobbyScene 'name="SpawnPoint1"'
Check-Contains "lobby:spawn4" $lobbyScene 'name="SpawnPoint4"'
Check-Regex "lobby:spawn_count_4" $lobbyScene 'name="SpawnPoint[1-4]"[\s\S]*name="SpawnPoint4"'
Check-Contains "menu:host" $menu "NetworkManager.host_game()"
Check-Contains "menu:join" $menu "NetworkManager.join_game_address(address)"
Check-Contains "campaign:host_broadcast" $campaign "NetworkManager.broadcast_level_selection(config)"
Check-Contains "campaign:client_follow" $campaign "func _on_network_level_selected(config: Dictionary)"
Check-Contains "campaign:reconnect" $campaign "func _on_reconnect_succeeded()"

Write-Output ""
Write-Output "== Authority RPC surface =="
$authority = Read-ProjectFile "game/scripts/network/battle_authority.gd"
Check-Contains "authority:server_guard" $authority "if multiplayer.get_unique_id() != NetworkManager.host_peer_id():"
Check-Contains "authority:skill_rpc" $authority "func _server_skill_cast("
Check-Contains "authority:hit_rpc" $authority "func _server_hit_event("
Check-Contains "authority:enemy_damage_rpc" $authority "func _server_enemy_damage("
Check-Contains "authority:player_damage_rpc" $authority "func _server_player_damage("
Check-Contains "authority:shield_rpc" $authority "func _server_shield("
Check-Contains "authority:shield_broadcast" $authority "func _client_player_shield("
Check-Contains "authority:slow_rpc" $authority "func _server_enemy_slow("
Check-Contains "authority:slow_base_speed" $authority 'target.get_meta("base_move_speed"'
Check-Contains "authority:coin_rpc" $authority "func _server_coin_collect("
Check-Contains "authority:item_rpc" $authority "func _server_item_pickup("
Check-Contains "authority:heal_rpc" $authority "func _server_heal("

Write-Output ""
Write-Output "== Combat sync =="
$controller = Read-ProjectFile "game/scripts/environment/test_scene_controller.gd"
Check-Contains "combat:player_position_rpc" $controller "func _remote_player_position("
Check-Contains "combat:enemy_position_rpc" $controller "func _remote_enemy_position("
Check-Contains "combat:enemy_health_rpc" $controller "func _remote_enemy_health("
Check-Contains "combat:enemy_death_rpc" $controller "func _remote_enemy_death("
Check-Contains "combat:full_state" $controller "func _sync_full_state_to_peer("
Check-Contains "combat:battle_ready" $controller "func _client_battle_ready("
Check-Contains "combat:reconnect_restore" $controller "func _restore_reconnected_player_state("
Check-Contains "combat:reconnect_resync" $controller "func _reset_client_battle_snapshot("
$hud = Read-ProjectFile "game/scripts/game_hud.gd"
Check-Contains "hud:shield_signal" $hud "shield_changed.connect"
Check-Contains "hud:shield_text" $hud "hud.shield_hp"
Check-Contains "hud:shield_text_zh" (Read-ProjectFile "data/i18n.csv") "护体 {shield}"

$spawner = Read-ProjectFile "game/scripts/enemy_spawner.gd"
Check-Contains "spawner:host_only" $spawner "if not BattleAuthority.is_authority:"
Check-Contains "spawner:spawn_rpc" $spawner "func _spawn_enemy_remote("
Check-Contains "spawner:late_join" $spawner "func sync_existing_enemies_to("
Check-Contains "spawner:director_players" $spawner "_director.set_player_count(_count_players())"

$objective = Read-ProjectFile "game/scripts/objectives/objective_manager.gd"
Check-Contains "objective:capture_rpc" $objective "func _sync_capture_progress("
Check-Contains "objective:full_state" $objective "func _sync_objective_state("
Check-Contains "objective:complete_rpc" $objective "func _client_complete("
Check-Contains "objective:fail_rpc" $objective "func _client_fail("

Write-Output ""
Write-Output "== Player damage / shield =="
$player = Read-ProjectFile "game/scripts/player.gd"
Check-Contains "player:damage_request" $player "BattleAuthority.request_player_damage(network_owner_id, amount, source_position)"
Check-Contains "player:shield_before_health" $player "if shield_points > 0:"
Check-Contains "player:shield_cap" $player "int(maximum_health * 0.4)"
Check-Contains "player:shield_signal" $player "signal shield_changed(current: int)"
Check-Contains "player:shield_broadcast" $player "BattleAuthority.broadcast_player_shield(network_owner_id, shield_points)"

Write-Output ""
Write-Output "== Tests =="
$pair = Read-ProjectFile "tests/run_pair.ps1"
Check-Contains "pair:headless" $pair "--headless"
Check-Contains "pair:timeout" $pair "TimeoutSeconds"
Check-Contains "pair:logs" $pair 'Join-Path $PSScriptRoot "artifacts"'
$lobbyHost = Read-ProjectFile "tests/lobby_host.gd"
$lobbyClient = Read-ProjectFile "tests/lobby_client.gd"
$combatHost = Read-ProjectFile "tests/combat_host.gd"
$combatClient = Read-ProjectFile "tests/combat_client.gd"
$reconnectHost = Read-ProjectFile "tests/reconnect_host.gd"
$reconnectClient = Read-ProjectFile "tests/reconnect_client.gd"
Check-Contains "test:lobby_port" $lobbyHost "const PORT := 24933"
Check-Contains "test:lobby_join" $lobbyClient 'NetworkManager.join_game("127.0.0.1", PORT)'
Check-Contains "test:combat_port" $combatHost "const PORT := 24931"
Check-Contains "test:combat_join" $combatClient 'NetworkManager.join_game("127.0.0.1", PORT)'
Check-Contains "test:reconnect_port" $reconnectHost "const PORT := 24934"
Check-Contains "test:reconnect_auto" $reconnectClient "NetworkManager._start_auto_reconnect()"
Check-Contains "test:reconnect_restore" $reconnectHost 'current.items.has("G03")'
Check-Contains "test:reconnect_position" $reconnectHost "position_restored"

Write-Output ""
Write-Output "== Known gaps (informational) =="
$steamRefs = Get-ChildItem -LiteralPath $Root -Recurse -File -Include *.gd,*.tscn,*.cfg |
    Where-Object { $_.FullName -notmatch "\\\.godot\\|\\tests\\artifacts\\" } |
    Select-String -Pattern @("GodotSteam", "SteamMultiplayerPeer", "Steam.createLobby", "steam_app_id")
if ($null -eq $steamRefs -or $steamRefs.Count -eq 0) {
    Write-Output "INFO steam_transport=absent (ENet only)"
}
$fourPlayerTests = Get-ChildItem -LiteralPath (Join-Path $Root "tests") -File -Filter "*.gd" |
    Select-String -Pattern @("player3", "player4", "4_player", "four_player")
if ($null -eq $fourPlayerTests -or $fourPlayerTests.Count -eq 0) {
    Write-Output "INFO four_player_automation=absent (manual 4-machine test required)"
}
$leaveCalls = Select-String -Path (Join-Path $Root "game/scripts/ui/pause_menu.gd") -Pattern "leave_game" -SimpleMatch -ErrorAction SilentlyContinue
if ($null -eq $leaveCalls -or $leaveCalls.Count -eq 0) {
    Write-Output "INFO pause_menu_leave_game=absent (may leave ghost peer)"
}

Write-Output ""
if ($script:Failures -eq 0) {
    Write-Output "RESULT PASS checks=$($script:Checks) failures=0"
    exit 0
}
Write-Output "RESULT FAIL checks=$($script:Checks) failures=$($script:Failures)"
exit 1
