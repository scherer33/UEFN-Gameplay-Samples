using { /Fortnite.com/Devices }
using { /Fortnite.com/Teams }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# ScoreSystem
#
# Keeps the authoritative score for both teams and decides when the match is won.
#
# The score is tracked in Verse rather than delegated to a `score_manager_device`
# because the win condition needs a reliable read of both teams at any moment and
# because the score manager does not expose per-team totals. The
# `score_manager_device` is still used by `CTFGameMode` to mirror the points to
# the in-game HUD.
#
# Slots follow the order returned by `GetTeamCollection().GetTeams()`: slot 0 is
# the first team of the experience (Red in the reference level) and slot 1 is the
# second one (Blue). The two scores are stored in two plain `int` fields because
# Verse arrays are immutable by value and do not support element assignment.
#
# The system works on team slots, not on agents: `CTFGameMode` resolves the slot
# of the scorer through `TeamManager` and passes it in, which keeps this class
# free of any dependency on the playspace.
# -------------------------------------------------------------------------------------
ScoreSystem := class<concrete>():

    # Points awarded for a successful capture.
    var PointsPerCapture : int = 1

    # Score required to win the match.
    var TargetScore : int = 3

    # Current score of team slot 0 (Red).
    var RedScore : int = 0

    # Current score of team slot 1 (Blue).
    var BlueScore : int = 0

    # Award `PointsPerCapture` to the team in `Slot` (0 = Red, 1 = Blue).
    # Returns true when this capture ended the match.
    AwardCapture(Slot:int):logic=
        if (Slot = 0):
            set RedScore = RedScore + PointsPerCapture
        else:
            set BlueScore = BlueScore + PointsPerCapture
        Logger.Print("Team slot {Slot} scored. Red: {RedScore}, Blue: {BlueScore}")
        return HasWon(Slot)

    # The current score of the team in `Slot` (0 = Red, 1 = Blue).
    GetScore(Slot:int)<transacts>:int=
        if (Slot = 0):
            return RedScore
        else:
            return BlueScore

    # Has the team in `Slot` reached `TargetScore`?
    HasWon(Slot:int)<transacts>:logic=
        return GetScore(Slot) >= TargetScore

    # Index of the team currently leading, if any. False when the score is tied.
    GetLeadingSlot()<transacts>:?int=
        if (RedScore > BlueScore):
            return option{0}
        if (BlueScore > RedScore):
            return option{1}
        return false

    # Clear all scores for a new match.
    Reset():void=
        set RedScore = 0
        set BlueScore = 0

    # Dedicated logger so CTF output is easy to filter in the editor log.
    Logger<public> : log = log{Channel := ctf_log_channel}
