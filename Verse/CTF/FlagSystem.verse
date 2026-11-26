using { /Fortnite.com/Devices }
using { /Fortnite.com/Teams }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# FlagController
#
# Owns the state machine for a single flag:
#
#     Available --(enemy picks it up)--> PickedUp --(delivered to a base)--> Captured
#          ^                                                            |
#          +-----------(flag dropped / returned to its stand)------------+
#
# The physical flag is a `capture_item_spawner_device` placed at the flag's home
# base. Verse never moves the device: Fortnite Creative already animates the flag
# and handles pickup, drop, return and capture, and this controller only reads
# those events to keep the game state consistent.
#
# `OwningTeam` is injected by `CTFGameMode` in `Bind()`, so the controller is
# always fully initialized before any event can reach it.
# -------------------------------------------------------------------------------------
FlagController := class<concrete>():

    # The device that spawns and holds the physical flag item.
    var Spawner<public> : capture_item_spawner_device = capture_item_spawner_device{}

    # The team that owns this flag; assigned in `Bind` before any event flows.
    var OwningTeam<public> : ?team = false

    # Current flag state.
    var State<public> : flag_state = flag_state.Available

    # The agent currently carrying the flag, if any.
    var Carrier<public> : ?agent = false

    # True once this flag has been captured and scored during the current carry.
    # The latch makes a capture idempotent: the capture can be reported both by
    # the flag spawner and by the capture area, and only the first report is
    # allowed to score.
    var Scored<public> : logic = false

    # True once the flag has been scored at least once this match.
    var HasBeenCapturedOnce<public> : logic = false

    # Dedicated logger so CTF output is easy to filter in the editor log.
    Logger<public> : log = log{Channel := ctf_log_channel}

    # Wire the device events to this controller's handlers and record the owner.
    # Called once by `CTFGameMode` during `OnBegin`.
    Bind(InTeam:team, InSpawner:capture_item_spawner_device):void=
        set OwningTeam = option{InTeam}
        set Spawner = InSpawner
        Spawner.ItemPickedUpEvent.Subscribe(OnItemPickedUp)
        Spawner.ItemDroppedEvent.Subscribe(OnItemDropped)
        Spawner.ItemReturnedEvent.Subscribe(OnItemReturned)

    # ---------------------------------------------------------------------------------
    # State transitions
    # ---------------------------------------------------------------------------------

    # An opposing player picked the flag up off its stand.
    OnItemPickedUp(Thief:agent):void=
        set State = flag_state.PickedUp
        set Carrier = option{Thief}
        set Scored = false
        Logger.Print("Flag of the owning team was picked up.")

    # The carrier dropped the flag on the ground.
    OnItemDropped(Dropper:agent):void=
        set State = flag_state.Dropped
        set Carrier = false
        Logger.Print("Flag was dropped on the ground.")

    # The flag was returned to its home stand.
    OnItemReturned(Returner:agent):void=
        set State = flag_state.Available
        set Carrier = false
        set Scored = false
        Logger.Print("Flag was returned to its base.")

    # Claim the capture of this flag. Returns true only for the first report of
    # a capture, so the point is awarded exactly once no matter how many devices
    # signal the same capture.
    MarkCaptured():logic=
        if (Scored):
            return false
        set Scored = true
        set State = flag_state.Captured
        set Carrier = false
        set HasBeenCapturedOnce = true
        Logger.Print("Flag was captured and scored.")
        return true

    # Is `Candidate` carrying this flag right now?
    IsCarriedBy(Candidate:agent):logic=
        if (HeldCarrier := Carrier?):
            return HeldCarrier = Candidate
        return false

    # Is `Candidate` a member of the team that owns this flag?
    # Fails when the controller has no owner (should not happen after `Bind`).
    IsOwnTeam(Candidate:agent, TeamCollection:fort_team_collection)<transacts><decides>:void=
        OwnerTeam := OwningTeam?
        CandidateTeam := TeamCollection.GetTeam[Candidate]
        CandidateTeam = OwnerTeam

    # Reset for a brand-new match.
    Reset():void=
        set State = flag_state.Available
        set Carrier = false
        set Scored = false
        set HasBeenCapturedOnce = false
