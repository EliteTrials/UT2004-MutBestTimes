//=============================================================================
// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PawnPreviewComponent extends GUIComponent;

var() editinline BTGUI_Pawn Pawn3D;
var() Vector Pawn3DPivot;

struct PreviewBounds
{
    var float Left, Top, Width, Height;
};

struct PreviewVehicle
{
    var BTGUI_ItemPreviewProp Model;
    var float Distance;
};

var private array<BTGUI_ItemPreviewProp> ItemModels;
var private array<BTClient_PreviewTrailer> ItemTrailers;
var private array<PreviewVehicle> ItemVehicles;
var private string PreviewItemId;
var private bool bHasVisualPreview, bShowingLoadout;

event Free()
{
    DestroyPawn3D();
    super.Free();
}

function InitPawn3D()
{
    local PlayerController player;
    local Pawn source;

    if (Pawn3D != none) {
        return;
    }

    player = PlayerOwner();
    if (player == none) {
        return;
    }
    source = player.Pawn;
    if (Vehicle(source) != none) {
        source = Vehicle(source).Driver;
    }
    Pawn3D = player.Spawn(class'BTGUI_Pawn', player);
    if (Pawn3D != none) {
        Pawn3D.SetupPreview(source);
    }
    else {
        Warn("Could not spawn BTGUI_Pawn!!!");
    }
}

function DestroyPawn3D()
{
    ClearPlayerItem();
    if (Pawn3D != none) {
        Pawn3D.Destroy();
    }
    Pawn3D = none;
}

function OnInternalRender( Canvas C )
{
    local vector camLoc, x, y, z, pivot;
    local rotator camRot, previewRot;
    local PreviewBounds viewportBounds, vehicleBounds;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;
    local byte oldStyle;
    local Color oldDrawColor;
    local Font oldFont;

    if (Pawn3D == none || ActualWidth() <= 16.0 || ActualHeight() <= 44.0) {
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

    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(ActualWidth(), ActualHeight());
    pivot = camLoc + Pawn3DPivot.X*x + Pawn3DPivot.Y*y + Pawn3DPivot.Z*z;
    viewportBounds.Left = ActualLeft() + 8.0;
    viewportBounds.Top = ActualTop() + 36.0;
    viewportBounds.Width = ActualWidth() - 16.0;
    viewportBounds.Height = ActualHeight() - 44.0;

    if (ItemVehicles.Length > 0 && !bShowingLoadout) {
        previewRot.Yaw -= 6500;
        DrawVehicles(C, viewportBounds, pivot, x, previewRot);
    } else {
        if (ItemVehicles.Length > 0) {
            vehicleBounds = viewportBounds;
            vehicleBounds.Height = viewportBounds.Height*0.37;
            vehicleBounds.Top += viewportBounds.Height - vehicleBounds.Height;
            viewportBounds.Height -= vehicleBounds.Height;
        }
        if (bHasVisualPreview) {
            previewRot.Yaw -= 2900;
        }
        DrawCharacter(C, viewportBounds, pivot, x, y, z, previewRot);
        if (ItemVehicles.Length > 0) {
            previewRot.Yaw -= 3600;
            DrawVehicles(C, vehicleBounds, pivot, x, previewRot);
        }
    }

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
}

private function DrawCharacter(
    Canvas C,
    PreviewBounds viewportBounds,
    vector pivot,
    vector forward,
    vector right,
    vector up,
    rotator previewRot)
{
    local coords head;
    local float offset, pullback;
    local int i;

    pullback = FMax(0.0, 0.78*viewportBounds.Width/viewportBounds.Height - 1.0)*Pawn3DPivot.X;
    Pawn3D.SetRotation(previewRot);
    Pawn3D.PrePivot = vect(0, 0, 0);
    Pawn3D.SetLocation(pivot + pullback*forward);
    DrawPreviewActor(C, Pawn3D, viewportBounds, true);

    if (ItemModels.Length > 0) {
        head = Pawn3D.GetBoneCoords('head');
        for (i = 0; i < ItemModels.Length; ++i) {
            offset = 14.0*(i - (ItemModels.Length - 1)*0.5);
            ItemModels[i].SetRotation(previewRot);
            ItemModels[i].SetLocation(head.Origin + offset*right);
            DrawPreviewActor(C, ItemModels[i], viewportBounds, false);
        }
    }
    if (ItemTrailers.Length > 0) {
        DrawItemTrailers(C, viewportBounds, right, up);
    }
}

private function DrawVehicles(Canvas C, PreviewBounds viewportBounds, vector pivot, vector forward, rotator previewRot)
{
    local PreviewBounds cell;
    local BTGUI_ItemPreviewProp model;
    local int i, columns, rows;
    local float pullback;

    columns = Min(ItemVehicles.Length, 3);
    rows = (ItemVehicles.Length + columns - 1)/columns;
    cell.Width = viewportBounds.Width/columns;
    cell.Height = viewportBounds.Height/rows;
    pullback = FMax(0.0, cell.Width/(2.0*cell.Height) - 1.0)*Pawn3DPivot.X;
    for (i = 0; i < ItemVehicles.Length; ++i) {
        model = ItemVehicles[i].Model;
        cell.Left = viewportBounds.Left + (i - (i/columns)*columns)*cell.Width;
        cell.Top = viewportBounds.Top + (i/columns)*cell.Height;
        model.SetRotation(previewRot);
        model.SetLocation(pivot + (ItemVehicles[i].Distance + pullback)*forward);
        DrawPreviewActor(C, model, cell, true);
    }
}

private function DrawPreviewActor(Canvas C, Actor subject, PreviewBounds viewportBounds, bool bClearDepth)
{
    C.DrawActorClipped(subject, false, viewportBounds.Left, viewportBounds.Top, viewportBounds.Width, viewportBounds.Height, bClearDepth, 90);
}

private function DrawItemTrailers(Canvas C, PreviewBounds viewportBounds, vector right, vector up)
{
    local int i, side;
    local float phase, direction;
    local coords foot;

    phase = Pawn3D.Level.TimeSeconds*7.0;
    for (i = 0; i < ItemTrailers.Length; ++i) {
        if (ItemTrailers[i] == none) {
            continue;
        }
        side = i & 1;
        foot = Pawn3D.GetBoneCoords(class'BTClient_TrailerInfo'.default.Bones[side]);
        direction = float(side*2 - 1);
        ItemTrailers[i].SetLocation(foot.Origin + direction*(7.0 + 5.0*Sin(phase) + 6.0*(i/2))*right + 5.0*Cos(phase)*up);
        DrawPreviewActor(C, ItemTrailers[i], viewportBounds, false);
    }
}

final function ClearPlayerItem()
{
    local int i;

    if (Pawn3D != none && bHasVisualPreview) {
        Pawn3D.ClearPreview();
    }
    for (i = 0; i < ItemModels.Length; ++i) {
        if (ItemModels[i] != none) {
            ItemModels[i].Destroy();
        }
    }
    for (i = 0; i < ItemVehicles.Length; ++i) {
        if (ItemVehicles[i].Model != none) {
            ItemVehicles[i].Model.Destroy();
        }
    }
    for (i = 0; i < ItemTrailers.Length; ++i) {
        if (ItemTrailers[i] != none) {
            ItemTrailers[i].Destroy();
        }
    }
    ItemModels.Length = 0;
    ItemVehicles.Length = 0;
    ItemTrailers.Length = 0;
    PreviewItemId = "";
    bHasVisualPreview = false;
    bShowingLoadout = false;
}

final function bool ApplyPlayerItem(BTClient_ClientReplication.sPlayerItemClient item)
{
    if (Pawn3D == none || item.Id == "") {
        ClearPlayerItem();
        return false;
    }
    if (!bShowingLoadout && PreviewItemId == item.Id) {
        return bHasVisualPreview;
    }

    ClearPlayerItem();
    PreviewItemId = item.Id;
    bHasVisualPreview = BuildPlayerItemPreview(item);
    return bHasVisualPreview;
}

final function ApplyLoadout(out array<BTClient_ClientReplication.sPlayerItemClient> items)
{
    local int i;

    ClearPlayerItem();
    if (Pawn3D == none) {
        return;
    }
    bShowingLoadout = true;
    for (i = 0; i < items.Length; ++i) {
        if (items[i].bEnabled && !class'BTClient_ClientReplication'.static.IsVaultedItem(items[i].Access) && BuildPlayerItemPreview(items[i])) {
            bHasVisualPreview = true;
        }
    }
}

private function bool BuildPlayerItemPreview(BTClient_ClientReplication.sPlayerItemClient item)
{
    local class<Actor> source;
    local class<BTItem_ChoppedLeg> legItem;
    local Material overlay;
    local Vehicle playerVehicle;
    local PlayerController player;
    local BTGUI_ItemPreviewProp model;
    local int index;

    if (item.Id ~= "Trailer" || item.ItemType ~= "FeetTrailer" || item.ItemType ~= "Trailer") {
        return BuildTrailerPreview();
    }
    if (item.ItemClass == "") {
        return false;
    }
    source = class<Actor>(DynamicLoadObject(item.ItemClass, class'Class', true));
    if (source == none) {
        return false;
    }
    if (item.PreviewOverlay != "") {
        overlay = Material(DynamicLoadObject(item.PreviewOverlay, class'Material', true));
    }
    if (ClassIsChildOf(source, class'Vehicle')) {
        if (source.default.Mesh == none && source.default.StaticMesh == none) {
            player = PlayerController(Pawn3D.Owner);
            if (player != none) {
                playerVehicle = Vehicle(player.Pawn);
            }
            if (playerVehicle != none && ClassIsChildOf(playerVehicle.Class, source)) {
                source = playerVehicle.Class;
            } else {
                source = class<Vehicle>(DynamicLoadObject("Onslaught.ONSHoverBike", class'Class', true));
            }
        }
        model = CreateItemModel(source, overlay);
        if (model == none) {
            return false;
        }
        index = ItemVehicles.Length;
        ItemVehicles.Length = index + 1;
        ItemVehicles[index].Model = model;
        ItemVehicles[index].Distance = FMax(20.0, source.default.CollisionRadius*1.35);
        return true;
    }
    if (ClassIsChildOf(Pawn3D.Class, source)) {
        if (overlay != none) {
            Pawn3D.SetOverlayMaterial(overlay, 999999.0, true);
            return true;
        }
        return false;
    }
    if (ClassIsChildOf(source, class'BTItem_ChoppedLeg')) {
        legItem = class<BTItem_ChoppedLeg>(source);
        Pawn3D.AddPreviewBoneScale(legItem.default.BoneScale, legItem.default.BoneName);
        return true;
    }

    // Copy render defaults to our own actor. Never spawn the equipped item's class.
    model = CreateItemModel(source, overlay);
    if (model == none) {
        return false;
    }
    ItemModels[ItemModels.Length] = model;
    return true;
}

private function BTGUI_ItemPreviewProp CreateItemModel(class<Actor> source, Material overlay)
{
    local BTGUI_ItemPreviewProp model;

    if (source == none) {
        return none;
    }
    model = Pawn3D.Spawn(class'BTGUI_ItemPreviewProp', Pawn3D);
    if (model == none) {
        return none;
    }
    if (!model.SetupVisual(source)) {
        model.Destroy();
        return none;
    }
    if (overlay != none) {
        model.SetOverlayMaterial(overlay, 999999.0, true);
    }
    return model;
}

private function bool BuildTrailerPreview()
{
    local PlayerController player;
    local BTClient_TrailerInfo trailerInfo;
    local Material trailerSkin;
    local int i, trailerIndex;
    local bool bUsePlayerSettings;
    local BTClient_PreviewTrailer trailer;

    player = PlayerController(Pawn3D.Owner);
    if (player != none) {
        foreach Pawn3D.DynamicActors(class'BTClient_TrailerInfo', trailerInfo) {
            if (trailerInfo.Owner == player || (player.Pawn != none && trailerInfo.Pawn == player.Pawn)) {
                bUsePlayerSettings = true;
                if (trailerInfo.RankSkin.TrailerTexture != "") {
                    trailerSkin = Material(DynamicLoadObject(trailerInfo.RankSkin.TrailerTexture, class'Material', true));
                }
                break;
            }
        }
    }
    trailerIndex = ItemTrailers.Length;
    ItemTrailers.Length = trailerIndex + 2;
    for (i = 0; i < 2; ++i) {
        trailer = Pawn3D.Spawn(class'BTClient_PreviewTrailer', Pawn3D);
        if (trailer == none) {
            continue;
        }
        ItemTrailers[trailerIndex + i] = trailer;
        trailer.SetDrawScale(1.0);
        if (bUsePlayerSettings) {
            trailer.mColorRange[0] = trailerInfo.RankSkin.TrailerColor[0];
            trailer.mColorRange[1] = trailerInfo.RankSkin.TrailerColor[1];
        }
        if (trailerSkin != none) {
            trailer.Skins[0] = trailerSkin;
        }
    }
    return ItemTrailers[trailerIndex] != none || ItemTrailers[trailerIndex + 1] != none;
}

defaultproperties
{
	Pawn3DPivot=(X=80,Y=0,Z=0)
    RenderWeight=0.2
    OnRender=OnInternalRender
}
