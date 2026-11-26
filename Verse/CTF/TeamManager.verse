using { /Fortnite.com/Devices }
using { /Fortnite.com/Teams }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# TeamManager
#
# Assigns every `agent` that joins the match to the smaller of the two teams and
# keeps the rosters balanced as players join or leave.
#
# A plain Verse class cannot call `GetPlayspace()` -- only a `creative_device` can --
# and there is no safe default value for a `fort_team_collection`. So every method
# here takes the collection as a parameter. `CTFGameMode` owns the only call to
# `GetPlayspace()` and passes the collection in.
#
# Team slots follow the order returned by `GetTeamCollection().GetTeams()`.
# Slot 0 is Red, slot 1 is Blue, matching the level layout in docs/.
# -------------------------------------------------------------------------------------
TeamManager := class<concrete>():

    # The two playable teams, in slot order.
    var Teams : []team = array{}

    # Record the teams once, at match start.
    Initialize(InTeams:[]team):void=
        set Teams = InTeams
        if (Teams.Length < 2):
            Logger.Print("TeamManager: fewer than two teams available, the CTF match cannot start.",
                ?Level := log_level.Error)

    # Move `InPlayer` onto whichever team currently has fewer `agent`s.
    # Ties resolve to slot 0, so the very first player always lands on Red.
    AssignToBalancedTeam(InPlayer:agent, Collection:fort_team_collection)<transacts>:void=
        if (Teams.Length < 2):
            return
        if (TargetSlot := SmallestTeamSlot(Collection), TargetTeam := Teams[TargetSlot]):
            if (Collection.AddToTeam[InPlayer, TargetTeam]):
                Logger.Print("Assigned a player to team slot {TargetSlot}.")

    # Index of the team with the fewest members. 0 when tied, favouring Red.
    SmallestTeamSlot(Collection:fort_team_collection)<transacts>:int=
        RedSize := TeamSize(0, Collection)
        BlueSize := TeamSize(1, Collection)
        if (RedSize <= BlueSize):
            return 0
        else:
            return 1

    # Member count of the team at `Slot`, or 0 when that slot is not present.
    TeamSize(Slot:int, Collection:fort_team_collection)<transacts>:int=
        if (Slot < 0, Slot >= Teams.Length):
            return 0
        Team := Teams[Slot]
        if (Roster := Collection.GetAgents[Team]):
            return Roster.Length
        return 0

    # Resolve the team slot of `Candidate`.
    # Returns false when the agent is not on one of the match teams.
    GetSlotOfAgent(Candidate:agent, Collection:fort_team_collection)<transacts>:?int=
        if (CandidateTeam := Collection.GetTeam[Candidate]):
            for (Slot -> Team : Teams):
                if (Team = CandidateTeam):
                    return option{Slot}
        return false

    # The team that occupies `Slot`, if that slot exists.
    GetTeamOfSlot(Slot:int)<transacts>:?team=
        if (Slot < 0, Slot >= Teams.Length):
            return false
        return option{Teams[Slot]}

    # Dedicated logger so CTF output is easy to filter in the editor log.
    Logger<public> : log = log{Channel := ctf_log_channel}
