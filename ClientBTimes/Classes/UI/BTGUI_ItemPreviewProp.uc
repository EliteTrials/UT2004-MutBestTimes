// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ItemPreviewProp extends Actor;

final function bool SetupVisual(class<Actor> source)
{
    // Hidden sprites are editor markers, often used by effect managers. They
    // should never be drawn as the equipped item's visual in the preview.
    if (source.default.DrawType == DT_Sprite && source.default.bHidden) {
        return false;
    }

    if (source.default.DrawType == DT_StaticMesh && source.default.StaticMesh != none) {
        SetStaticMesh(source.default.StaticMesh);
        SetDrawType(DT_StaticMesh);
    } else if (source.default.DrawType == DT_Mesh && source.default.Mesh != none) {
        LinkMesh(source.default.Mesh);
        SetDrawType(DT_Mesh);
    } else if (source.default.DrawType == DT_Sprite && source.default.Texture != none) {
        Texture = source.default.Texture;
        SetDrawType(DT_Sprite);
    } else {
        return false;
    }

    SetDrawScale(source.default.DrawScale);
    SetDrawScale3D(source.default.DrawScale3D);
    PrePivot = source.default.PrePivot;
    Skins = source.default.Skins;
    return true;
}

defaultproperties
{
    DrawType=DT_None
    Physics=PHYS_None
    RemoteRole=ROLE_None
    bGameRelevant=true
    bHidden=true
    bUnlit=true
    bCollideActors=false
    bCollideWorld=false
    bBlockActors=false
    bBlockPlayers=false
    bBlockZeroExtentTraces=false
    bBlockNonZeroExtentTraces=false
    bAcceptsProjectors=false
    bShadowCast=false
    bActorShadows=false
}
