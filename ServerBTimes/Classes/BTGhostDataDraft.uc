// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostDataDraft extends Object
    dependson(BTGhostData);

struct SavedGhostDraft
{
    var string PlayerGuid, MapName;
    var array<BTGhostData.sMovesDataType> Frames;
    var array<Actor.EPhysics> FramePhysics;
    var float FramesPerSecond;
};

var SavedGhostDraft Draft;
