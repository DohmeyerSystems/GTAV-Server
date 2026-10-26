-- English (en) — prompt_poker_texas_holdem_script localization
return {
    -- Brand
    poker = 'Poker',
    pokerTable = 'Poker Table',

    -- Lobby / ready
    lobbyWaiting        = 'Waiting for players',
    lobbyPlayersCount   = '%d / %d players',
    lobbyReady          = 'Ready',
    lobbyNotReady       = 'Not ready',
    lobbyPressReady     = 'Press [%s] when ready',
    lobbyUnready        = 'Press [%s] to unready',
    lobbyStartingIn     = 'Starting in %ds',
    lobbyNeedPlayers    = 'Need at least %d players',

    -- Buy-in
    buyInTitle          = 'Buy in',
    buyInPrompt         = 'Enter amount between $%d and $%d',
    buyInConfirm        = 'Buy in',
    buyInCancel         = 'Cancel',
    buyInTooLow         = 'Minimum buy-in is $%d',
    buyInTooHigh        = 'Maximum buy-in is $%d',

    -- Actions
    actionFold          = 'Fold',
    actionCall          = 'Call',
    actionCallFor       = 'Call $%d',
    actionCheck         = 'Check',
    actionRaise         = 'Raise',
    actionRaiseTo       = 'Raise to $%d',
    actionAllIn         = 'All-in',
    actionPostBlind     = 'Post $%d',
    actionMinRaise      = 'Min',
    actionPot           = 'Pot',
    actionHalfPot       = '½ Pot',

    -- Rounds
    roundPreflop        = 'Preflop',
    roundFlop           = 'Flop',
    roundTurn           = 'Turn',
    roundRiver          = 'River',
    roundShowdown       = 'Showdown',

    -- Position tags
    posDealer           = 'D',
    posSmallBlind       = 'SB',
    posBigBlind         = 'BB',

    -- HUD labels
    hudPot              = 'POT',
    hudYourTurn         = 'Your turn',
    hudWaitingFor       = 'Waiting for %s',
    hudLastRaise        = '+$%d',
    hudStack            = '$%d',

    -- Hand ranks (showdown reveal)
    handHighCard        = 'High Card',
    handPair            = 'Pair',
    handTwoPair         = 'Two Pair',
    handThreeKind       = 'Three of a Kind',
    handStraight        = 'Straight',
    handFlush           = 'Flush',
    handFullHouse       = 'Full House',
    handFourKind        = 'Four of a Kind',
    handStraightFlush   = 'Straight Flush',
    handRoyalFlush      = 'Royal Flush',

    -- Showdown / results
    winnerTakes         = '%s wins $%d',
    winnerTakesWith     = '%s wins $%d with %s',
    potSplit            = 'Pot split',
    handFoldedOut       = 'All folded — %s takes the pot',

    -- Legend / keybind hints
    legendTitle         = 'Controls',
    legendFold          = 'Fold',
    legendCall          = 'Call / Check',
    legendRaise         = 'Raise',
    legendPeek          = 'Peek cards',
    legendCursor        = 'Cursor',
    legendReady         = 'Ready',
    legendLeave         = 'Leave',
    legendHide          = 'Hide controls',
    legendFocusCam      = 'Focus cam',
    legendEmotes        = 'Emotes',
    legendUnavailable   = 'Unavailable',
    helpPill            = 'Help',

    -- Emotes / flair
    emoteFistPump       = 'Fist Pump',
    emoteFacePalm       = 'Face Palm',
    emoteSlowClap       = 'Slow Clap',
    emoteNoWay          = 'No Way',
    emoteMock           = 'Mock',
    animSmoke           = 'Smoke',
    animDrink           = 'Drink',
    animPhone           = 'Phone',
    animStop            = 'Stop',

    -- Notifications
    notifyJoinedTable   = 'Joined table',
    notifyLeftTable     = 'Left table',
    notifyReady         = 'Marked ready',
    notifyUnready       = 'Marked not ready',
    notifyBusted        = 'Out of chips — rebuy or leave',
    notifyActionTimeout = 'You took too long — auto-folded',
    notifyFolded        = 'Folded',
    notifyChecked       = 'Checked',
    notifyCalled        = 'Called $%d',
    notifyRaised        = 'Raised to $%d',
    notifyAllIn         = 'All-in $%d',
    notifyPaid          = 'Paid $%d',
    notifyReceived      = 'Received $%d',

    -- Errors
    errNotSeated        = 'Sit at a table first.',
    errTableFull        = 'Table is full',
    errGameInProgress   = 'Hand already in progress — wait for next',
    errNotEnoughMoney   = 'Not enough money',
    errInvalidAmount    = 'Invalid amount',
    errNotYourTurn      = 'Not your turn',
    errCannotCheck      = 'Cannot check — must call or fold',
    errMustRaiseMore    = 'Raise must be at least $%d',

    -- Creator (dev/admin, may stay English)
    creatorTitle        = 'Poker Table Creator',
    creatorPlaceTable   = 'Place Table',
    creatorRemoveTable  = 'Remove Table',
    creatorNoAccess     = 'No access to creator',
}
