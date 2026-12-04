// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostDataDraft extends Object
    dependson(BTGhostData);

struct SavedGhostDraft
{
    var string PlayerGuid;
    var int PlayerId;
    var string MapName;
    var int MapId;
    var float FramesPerSecond;
    var array<BTGhostData.sGhostMoveDataType> Moves;
    var array<Vector> VelocityFrames, AccelerationFrames;
    var array<Rotator> RotationFrames;
};

var SavedGhostDraft Draft;
var BTGhostData.sGhostTimelineData Timeline;
