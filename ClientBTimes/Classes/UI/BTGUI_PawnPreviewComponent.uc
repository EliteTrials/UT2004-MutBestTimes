//=============================================================================
// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PawnPreviewComponent extends GUIComponent;

var() editinline BTGUI_Pawn Pawn3D;
var() Vector Pawn3DPivot;

event Free()
{
    DestroyPawn3D();
    super.Free();
}

function InitPawn3D()
{
    if (Pawn3D != none) {
        return;
    }

    Pawn3D = PlayerOwner().Spawn(class'BTGUI_Pawn', PlayerOwner());
    if (Pawn3D != none) {
        Pawn3D.SetupPreview(PlayerOwner().Pawn);
    }
    else {
        Warn("Could not spawn BTGUI_Pawn!!!");
    }
}

function DestroyPawn3D()
{
    if (Pawn3D != none) {
        Pawn3D.Destroy();
    }
    Pawn3D = none;
}

function OnInternalRender( Canvas C )
{
    local Vector camLoc, x, y, z;
    local Rotator camRot, previewRot;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;
    local byte oldStyle;
    local Color oldDrawColor;
    local Font oldFont;

    if (Pawn3D == none) {
        return;
    }

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;

    C.GetCameraLocation( camLoc, camRot );
    GetAxes(camRot, x, y, z);

    previewRot.Yaw = camRot.Yaw + 32768;
    Pawn3D.SetRotation(previewRot);
    Pawn3D.PrePivot = vect(0,0,0);
    Pawn3D.SetLocation(camLoc + Pawn3DPivot.X*x + Pawn3DPivot.Y*y + Pawn3DPivot.Z*z);

    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(ActualWidth(), ActualHeight());
    C.DrawActorClipped(
        Pawn3D,
        false,
        ActualLeft() + 8,
        ActualTop() + 36,
        ActualWidth() - 16,
        ActualHeight() - 44,
        true,
        90
    );

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
}

function ApplyPlayerItem( BTClient_ClientReplication.sPlayerItemClient item )
{
    local Actor previewActor;
    local Class<Actor> previewClass;

    if (item.itemClass == "") {
        return;
    }

    Pawn3D.ClearPreview();
    if (item.itemClass == "Engine.Pawn") {
        Pawn3D.SetOverlayMaterial( item.IconTexture, 999999, true );
    } else {
        previewClass = class<Actor>(DynamicLoadObject(item.itemClass, class'class', true));
        if (previewClass != none) {
            previewActor = Pawn3D.Spawn(previewClass, Pawn3D);
            if (previewActor != none) {
                Pawn3D.AttachToBone(previewActor, 'head');
            }
        }
    }
}

defaultproperties
{
	Pawn3DPivot=(X=80,Y=0,Z=0)
    RenderWeight=0.2
    OnRender=OnInternalRender
}
