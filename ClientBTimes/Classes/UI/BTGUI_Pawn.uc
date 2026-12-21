//=============================================================================
// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
// A pawn to be used for rendering on a GUI.
//=============================================================================
class BTGUI_Pawn extends xPawn;

var private int PreviewBoneScales;

function SetupPreview(Pawn other, PlayerController player)
{
    local xUtil.PlayerRecord record;
    local string characterName;

    // A dead pawn may already have switched to its skeleton mesh.
    if (other != none && other.Mesh != none
        && (xPawn(other) == none || (xPawn(other).bAlreadySetup
            && !xPawn(other).bSkeletized && other.Mesh != xPawn(other).SkeletonMesh))) {
        LinkMesh(other.Mesh);
        Skins = other.Skins;
    } else {
        Skins.Length = 0;
        if (player.PlayerReplicationInfo != none) {
            characterName = player.PlayerReplicationInfo.CharacterName;
        }
        if (characterName != "") {
            record = class'xUtil'.static.FindPlayerRecord(characterName);
        }
        if (record.Species == none && xPlayer(player) != none) {
            record = xPlayer(player).PawnSetupRecord;
        }
        if (record.Species != none && record.MeshName != "") {
            record.Species.static.Setup(self, record);
        }
    }
    LoopAnim('Idle_Rest', 1.0);
}

final function ClearPreview()
{
    local int i;

    if (OverlayMaterial != none) {
        SetOverlayMaterial(none, 0.0, true);
    }
    for (i = 0; i < PreviewBoneScales; ++i) {
        SetBoneScale(i);
    }
    PreviewBoneScales = 0;
}

final function AddPreviewBoneScale(float scale, name bone)
{
    SetBoneScale(PreviewBoneScales++, scale, bone);
}

defaultproperties
{
	bAlwaysTick=true

    bCanBeDamaged=false
    bGameRelevant=true
    bDontPossess=true
    bCollideActors=false
    bCollideWorld=false
    bBlockActors=false
    bProjTarget=false
	RemoteRole=ROLE_None

    bOwnerNoSee=false
    bHidden=true
    bUnlit=true
    AmbientGlow=200
    DrawScale=1.0

    Mesh=None

    Physics=PHYS_None
    bPhysicsAnimUpdate=false
    RotationRate=(Yaw=0,Roll=0,Pitch=0)
    bServerMoveSetPawnRot=false
    bUseDynamicLights=false
    MaxLights=0

    GruntVolume=0.0
    FootstepVolume=0.0
}
