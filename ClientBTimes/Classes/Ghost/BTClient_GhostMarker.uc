class BTClient_GhostMarker extends Actor;

var int MoveIndex;
var float MoveTimeIndex;
var Vector LastRenderScr;
var float LastRenderTimeX;
var float LastRecordTimeDelta;

replication
{
    reliable if( bNetInitial )
        MoveIndex, MoveTimeIndex;
}

defaultproperties
{
    // bHidden=true
    bStatic=false
    bNoDelete=false
    Texture=none

    bMovable=false
    RemoteRole=ROLE_DumbProxy
    bReplicateMovement=true
    bNetInitialRotation=true
    NetUpdateFrequency=1
    NetPriority=0.1
	bOnlyDirtyReplication=true
    CullDistance=1024

    bBlockZeroExtentTraces=false
    bBlockNonZeroExtentTraces=false
}

