//=============================================================================
// Copyright 1018-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTLevelPod extends Actor;

function UsedBy(Pawn other)
{
    local BTClient_ClientReplication client;

    if (other == none || PlayerController(other.Controller) == none) {
        return;
    }

    client = class'BTClient_ClientReplication'.static.GetRep(PlayerController(other.Controller));
    if (client != none && client.IsAtCheckpointResumeSpawn(other)) {
        client.ClientOpenCheckpointMenu();
        return;
    }

    PlayerController(other.Controller).ClientOpenMenu(string(class'BTGUI_LevelMenu'), false);
}

simulated function RenderOverlays(Canvas c)
{
    // TODO: Render a USE ME overlay
}

defaultproperties
{
    bHidden=true
    CollisionRadius=80
    CollisionHeight=80
    bCollideActors=true
    RemoteRole=ROLE_None
}