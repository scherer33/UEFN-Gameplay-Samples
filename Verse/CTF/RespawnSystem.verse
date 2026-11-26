using { /Fortnite.com/Devices }
using { /Fortnite.com/Teams }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# RespawnSystem
#
# Handles eliminated players: waits out the respawn delay, then puts the player
# back on their team's spawn point.
#
# Spawn positions come from one `player_spawner_device` per team -- the same
# devices that drop players into the match. Reading the device transform keeps
# respawn points in sync with the level layout without hard-coding coordinates.
#
# The team slot of the eliminated player is resolved by `CTFGameMode` (through
# `TeamManager`) and passed in, because a plain class cannot call `GetPlayspace()`.
# -------------------------------------------------------------------------------------
RespawnSystem := class<concrete>():

    # Spawn device for team slot 0 (Red).
    var RedSpawner : player_spawner_device = player_spawner_device{}

    # Spawn device for team slot 1 (Blue).
    var BlueSpawner : player_spawner_device = player_spawner_device{}

    # Seconds to wait before a player respawns.
    var RespawnDelay : float = 5.0

    # Dedicated logger so CTF output is easy to filter in the editor log.
    Logger<public> : log = log{Channel := ctf_log_channel}

    # Queue a respawn for an eliminated player.
    OnEliminated(Eliminated:agent, Slot:int):void=
        spawn:
            RespawnAfterDelay(Eliminated, Slot)

    # Wait out the respawn delay, then place the player on their spawn point.
    RespawnAfterDelay(Eliminated:agent, Slot:int)<suspends>:void=
        Sleep(RespawnDelay)
        Spawner := if (Slot = 0) then RedSpawner else BlueSpawner
        SpawnPoint := Spawner.GetTransform()
        Eliminated.Respawn(SpawnPoint.Translation, SpawnPoint.Rotation)
        Logger.Print("Player respawned on team slot {Slot}.")
