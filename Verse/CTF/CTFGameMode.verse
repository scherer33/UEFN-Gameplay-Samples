using { /Fortnite.com/Devices }
using { /Fortnite.com/Teams }
using { /Fortnite.com/Playspaces }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# CTFGameMode
#
# The single `creative_device` that wires the Capture The Flag match together.
#
# Design (see docs/CaptureTheFlag.md):
#
#   Match Start --> Assign Teams --> Start Timer
#        |
#        v
#   Enemy picks up the flag --> Carrier runs to their own base --> Score
#        |                                                      |
#        +--- Flag dropped / returned --> Flag back on its stand v
#                                             Win when TargetScore is reached
#
# This device is the ONLY place that calls `GetPlayspace()`. Plain Verse service
# classes cannot reach it, so every service receives what it needs as a method
# parameter -- which keeps them testable and free of hidden global state.
#
# Level setup required in UEFN:
#
#   * 2 x `capture_item_spawner_device`  -- the flags, one at each base
#   * 2 x `capture_area_device`          -- the bases, one per team
#   * 2 x `player_spawner_device`        -- the team spawn points
#   * 1 x `score_manager_device`         -- mirrors the team score to the HUD
#   * 1 x `timer_device`                 -- the match countdown
#   * 1 x `end_game_device`              -- ends the round on a win
#   * 1 x `elimination_manager_device`   -- reports eliminations
#   * 1 x `hud_message_device`           -- announces captures
#
# The capture areas are wired in the editor, not in code: each base must accept
# the *opposing* team's flag item, so a Red player who stole the Blue flag scores
# by delivering it to the Red base. Verse never moves the devices -- Fortnite
# Creative already animates the flags and handles pickup, drop and return.
#
# All of the devices above are assigned to the `@editable` slots below in the editor.
# -------------------------------------------------------------------------------------
ctf_game_mode := class(creative_device):

    # ---------------------------------------------------------------------------------
    # Devices assigned in the UEFN editor
    # ---------------------------------------------------------------------------------

    # The flag that belongs to team slot 0 (Red), placed at Red's base.
    @editable
    RedFlagSpawner : capture_item_spawner_device = capture_item_spawner_device{}

    # The flag that belongs to team slot 1 (Blue), placed at Blue's base.
    @editable
    BlueFlagSpawner : capture_item_spawner_device = capture_item_spawner_device{}

    # The capture zone inside Red's base, configured to accept the Blue flag.
    @editable
    RedBase : capture_area_device = capture_area_device{}

    # The capture zone inside Blue's base, configured to accept the Red flag.
    @editable
    BlueBase : capture_area_device = capture_area_device{}

    # Red's spawn point, used for Red respawns.
    @editable
    RedSpawner : player_spawner_device = player_spawner_device{}

    # Blue's spawn point, used for Blue respawns.
    @editable
    BlueSpawner : player_spawner_device = player_spawner_device{}

    # Mirrors the Verse-tracked team score to the in-game HUD.
    @editable
    ScoreManager : score_manager_device = score_manager_device{}

    # Countdown for the whole match.
    @editable
    RoundTimer : timer_device = timer_device{}

    # Ends the round when a team wins or time runs out.
    @editable
    EndGame : end_game_device = end_game_device{}

    # Reports player eliminations so the RespawnSystem can act.
    @editable
    Eliminations : elimination_manager_device = elimination_manager_device{}

    # Announces captures and results to every player.
    @editable
    Announcer : hud_message_device = hud_message_device{}

    # ---------------------------------------------------------------------------------
    # Tunables
    # ---------------------------------------------------------------------------------

    # Points required to win.
    @editable
    TargetScore : int = 3

    # Match length in seconds.
    @editable
    MatchDuration : float = 600.0

    # Points awarded for one capture.
    @editable
    PointsPerCapture : int = 1

    # Seconds before a respawn.
    @editable
    RespawnDelay : float = 5.0

    # ---------------------------------------------------------------------------------
    # Services
    # ---------------------------------------------------------------------------------

    # Balances players across the two teams and resolves team slots.
    Teams : TeamManager = TeamManager{}

    # Owns the authoritative team score and the win condition.
    Score : ScoreSystem = ScoreSystem{}

    # Puts eliminated players back on their team's spawn point.
    Respawns : RespawnSystem = RespawnSystem{}

    # State machine for Red's flag.
    RedFlag : FlagController = FlagController{}

    # State machine for Blue's flag.
    BlueFlag : FlagController = FlagController{}

    # The teams of this match, discovered once in `OnBegin`.
    var MatchTeams : []team = array{}

    # ---------------------------------------------------------------------------------
    # Lifecycle
    # ---------------------------------------------------------------------------------

    OnBegin<override>()<suspends>:void=
        # 1. Discover the two teams that make up the match.
        Collection := GetPlayspace().GetTeamCollection()
        set MatchTeams = Collection.GetTeams()
        if (MatchTeams.Length < 2):
            Logger.Print("Capture The Flag needs at least two teams in the experience.",
                ?Level := log_level.Error)
            return

        # 2. Rewire each service to this match's tunables.
        set Score.PointsPerCapture = PointsPerCapture
        set Score.TargetScore = TargetScore

        set Respawns.RedSpawner = RedSpawner
        set Respawns.BlueSpawner = BlueSpawner
        set Respawns.RespawnDelay = RespawnDelay

        Teams.Initialize(MatchTeams)

        # 3. Attach each flag to its device and owning team.
        BindFlags()

        # 4. A capture can be reported by the flag spawner and by the capture
        #    area. The flag keeps a latch, so the point is awarded exactly once.
        RedFlagSpawner.ItemCapturedEvent.Subscribe(OnRedFlagCaptured)
        BlueFlagSpawner.ItemCapturedEvent.Subscribe(OnBlueFlagCaptured)
        RedBase.ItemIsDeliveredEvent.Subscribe(OnFlagDelivered)
        BlueBase.ItemIsDeliveredEvent.Subscribe(OnFlagDelivered)

        # 5. Eliminations feed the respawn system.
        Eliminations.EliminatedEvent.Subscribe(OnAgentEliminated)

        # 6. Balance whoever is already in the match, then start the clock.
        for (InPlayer : GetPlayspace().GetPlayers()):
            Teams.AssignToBalancedTeam(InPlayer, Collection)
        GetPlayspace().PlayerAddedEvent().Subscribe(OnPlayerJoined)

        RoundTimer.SetMaxDuration(MatchDuration)
        RoundTimer.SuccessEvent.Subscribe(OnMatchTimerExpired)
        RoundTimer.Start()

        Logger.Print("Capture The Flag match started.")

    # Attach each flag controller to its flag device and owning team.
    BindFlags():void=
        RedTeam := MatchTeams[0]
        BlueTeam := MatchTeams[1]
        RedFlag.Bind(RedTeam, RedFlagSpawner)
        BlueFlag.Bind(BlueTeam, BlueFlagSpawner)

    # ---------------------------------------------------------------------------------
    # Player flow
    # ---------------------------------------------------------------------------------

    # A player joined mid-match; assign them to the smaller team.
    OnPlayerJoined(InPlayer:player):void=
        Teams.AssignToBalancedTeam(InPlayer, GetPlayspace().GetTeamCollection())

    # A player was eliminated; queue a respawn on their team spawn point.
    OnAgentEliminated(Eliminated:agent):void=
        Collection := GetPlayspace().GetTeamCollection()
        if (Slot := Teams.GetSlotOfAgent(Eliminated, Collection)):
            Respawns.OnEliminated(Eliminated, Slot)

    # ---------------------------------------------------------------------------------
    # Capture resolution
    # ---------------------------------------------------------------------------------

    # Red's flag was captured: the carrier delivered it to a base.
    OnRedFlagCaptured(Captor:agent):void=
        HandleCapture(Captor, RedFlag)

    # Blue's flag was captured: the carrier delivered it to a base.
    OnBlueFlagCaptured(Captor:agent):void=
        HandleCapture(Captor, BlueFlag)

    # A capture area accepted an item. The flag that was delivered is the one
    # the delivering agent was carrying.
    OnFlagDelivered(Deliverer:agent):void=
        if (RedFlag.IsCarriedBy(Deliverer)):
            HandleCapture(Deliverer, RedFlag)
        else:
            if (BlueFlag.IsCarriedBy(Deliverer)):
                HandleCapture(Deliverer, BlueFlag)

    # Resolve a capture. `MarkCaptured` returns true only for the first report of
    # a capture, so a capture signalled by two devices scores exactly once.
    HandleCapture(Captor:agent, CapturedFlag:FlagController):void=
        if (CapturedFlag.MarkCaptured()):
            WarnAboutOwnTeamCapture(Captor, CapturedFlag)
            AwardCapture(Captor)

    # The capturing agent is expected to be on the opposing team. When it is not,
    # the capture area is most likely accepting the wrong flag item, so the
    # problem is reported instead of failing silently.
    WarnAboutOwnTeamCapture(Captor:agent, CapturedFlag:FlagController):void=
        Collection := GetPlayspace().GetTeamCollection()
        if (CapturedFlag.IsOwnTeam(Captor, Collection)):
            Logger.Print("A flag was captured by a member of the team that owns it. Check the capture area settings.",
                ?Level := log_level.Warning)

    # Give the point, mirror it to the HUD, announce it and end the match if won.
    AwardCapture(Scorer:agent):void=
        Collection := GetPlayspace().GetTeamCollection()
        if (Slot := Teams.GetSlotOfAgent(Scorer, Collection)):
            ScoreManager.SetScoreAward(PointsPerCapture)
            ScoreManager.Activate(Scorer)
            if (Score.AwardCapture(Slot)):
                MatchWon(Scorer)
            else:
                AnnounceToAll("Flag captured!")
        else:
            Logger.Print("A capture was reported by an agent that is not on a match team.",
                ?Level := log_level.Warning)

    # ---------------------------------------------------------------------------------
    # Match end
    # ---------------------------------------------------------------------------------

    # A team reached `TargetScore`; end the round with them as the winner.
    MatchWon(WinningAgent:agent):void=
        Logger.Print("A team reached the target score.")
        AnnounceToAll("Victory!")
        EndGame.Activate(WinningAgent)

    # Time ran out; the leading team wins, otherwise the round ends in a draw.
    OnMatchTimerExpired(MaybeAgent:?agent):void=
        if (Lead := Score.GetLeadingSlot()):
            if (LeaderTeam := Teams.GetTeamOfSlot(Lead)):
                Collection := GetPlayspace().GetTeamCollection()
                if (Winners := Collection.GetAgents[LeaderTeam]):
                    if (Winners.Length > 0):
                        Logger.Print("The match timer expired; the leading team wins.")
                        MatchWon(Winners[0])
                        return

        # A genuine draw: end the round using the level designer's default
        # `end_game_device` configuration, with the first player as the agent.
        Logger.Print("The match timer expired with a tied score.")
        AnnounceToAll("Draw!")
        Players := GetPlayspace().GetPlayers()
        if (Players.Length > 0):
            EndGame.Activate(Players[0])

    # ---------------------------------------------------------------------------------
    # Helpers
    # ---------------------------------------------------------------------------------

    # Show `Text` on every player's screen.
    AnnounceToAll(Text:string):void=
        Announcer.Show(StringToMessage(Text))

    # Dedicated logger so CTF output is easy to filter in the editor log.
    Logger<public> : log = log{Channel := ctf_log_channel}
