class BTClient_GhostMarker extends Actor;

var int MoveIndex;
// Elapsed time in the recording when the ghost reached this marker.
var float MarkerRecordTime;
var Vector LastRenderScr;
var float LastRenderTimeX;
var float LastRecordTimeDelta;

replication
{
    reliable if( bNetInitial )
        MoveIndex, MarkerRecordTime;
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

