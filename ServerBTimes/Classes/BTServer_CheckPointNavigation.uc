//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
// This class cannot be renamed, because it is being checked by name by external mutators too.
//=============================================================================
class BTServer_CheckPointNavigation extends PlayerStart
    notplaceable;

var bool bPlayerSet;

function Reset();

function UsedBy(Pawn user)
{
    local PlayerController player;
    local BTClient_ClientReplication client;

    player = PlayerController(Owner);
    if (player == none || user == none || user != player.Pawn || user.LastStartSpot != self) {
        return;
    }

    client = class'BTClient_ClientReplication'.static.GetRep(player);
    if (client != none && client.CPRI != none && client.CPRI.IsNearCheckpointHistory(user)) {
        client.ClientOpenCheckpointMenu();
    }
}

defaultproperties
{
    bEnabled=false
    bStatic=false
    bNoDelete=false
    bCollideActors=true
    bBlockActors=false
    bBlockPlayers=false
}
