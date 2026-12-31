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

struct PreviewModel
{
    var BTGUI_ItemPreviewProp Model;
    var float Distance, Radius;
    var vector CenterOffset;
};

var private array<BTGUI_ItemPreviewProp> ItemModels;
var private array<BTClient_PreviewTrailer> ItemTrailers;
var private array<PreviewModel> StandaloneModels;
var private BTGUI_ItemPreviewProp HeldWeaponModel;
var private string PreviewItemId;
var private bool bHasVisualPreview, bShowingLoadout;
var private float NextAppearanceAttempt;

event Free()
{
    DestroyPawn3D();
    super.Free();
}

function InitPawn3D()
{
    local PlayerController player;

    if (IsPawnPreviewUsable()) {
        return;
    }
    if (Pawn3D != none) {
        Pawn3D = none;
        ForgetPlayerItemReferences();
    }

    player = PlayerOwner();
    if (player == none) {
        return;
    }
    Pawn3D = player.Spawn(class'BTGUI_Pawn', player);
    if (Pawn3D != none) {
        SetupPawnAppearance(player);
    }
    else {
        Warn("Could not spawn BTGUI_Pawn!!!");
    }
}

private function SetupPawnAppearance(PlayerController player)
{
    local Pawn source;

    if (player == none) {
        return;
    }
    source = player.Pawn;
    if (Vehicle(source) != none) {
        source = Vehicle(source).Driver;
    }
    Pawn3D.SetupPreview(source, player);
}

function DestroyPawn3D()
{
    if (!IsPawnPreviewUsable()) {
        Pawn3D = none;
        ForgetPlayerItemReferences();
        return;
    }

    ClearPlayerItem();
    if (IsPawnPreviewUsable()) {
        Pawn3D.Destroy();
    }
    Pawn3D = none;
    ForgetPlayerItemReferences();
}

private function bool IsPawnPreviewUsable()
{
    if (Pawn3D == none) {
        return false;
    }
    if (Pawn3D.bDeleteMe) {
        return false;
    }
    if (Pawn3D.Level == none) {
        return false;
    }
    if (Pawn3D.Level.bLevelChange) {
        return false;
    }
    return true;
}

private function bool IsPreviewActorUsable(Actor previewActor)
{
    if (previewActor == none) {
        return false;
    }
    if (previewActor.bDeleteMe) {
        return false;
    }
    if (!IsPawnPreviewUsable()) {
        return false;
    }
    return previewActor.Level == Pawn3D.Level && previewActor.Owner == Pawn3D;
}

function OnInternalRender( Canvas C )
{
    local vector camLoc, x, y, z, pivot;
    local rotator camRot, previewRot;
    local PreviewBounds viewportBounds, modelBounds;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;
    local byte oldStyle;
    local Color oldDrawColor;
    local Font oldFont;

    if (!IsPawnPreviewUsable()) {
        Pawn3D = none;
        ForgetPlayerItemReferences();
        return;
    }
    if (Pawn3D.Mesh == none) {
        // The character selection can arrive after the menu opens.
        if (Pawn3D.Level.TimeSeconds >= NextAppearanceAttempt) {
            NextAppearanceAttempt = Pawn3D.Level.TimeSeconds + 1.0;
            SetupPawnAppearance(PlayerOwner());
        }
        if (Pawn3D.Mesh == none && StandaloneModels.Length == 0) {
            return;
        }
    }
    if (ActualWidth() <= 16.0 || ActualHeight() <= 44.0) {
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

    if (StandaloneModels.Length > 0 && (!bShowingLoadout || Pawn3D.Mesh == none)) {
        previewRot.Yaw -= 6500;
        DrawStandaloneModels(C, viewportBounds, camLoc, pivot, x, previewRot);
    } else {
        if (StandaloneModels.Length > 0) {
            modelBounds = viewportBounds;
            modelBounds.Height = viewportBounds.Height*0.37;
            modelBounds.Top += viewportBounds.Height - modelBounds.Height;
            viewportBounds.Height -= modelBounds.Height;
        }
        if (bHasVisualPreview) {
            previewRot.Yaw -= 2900;
        }
        DrawCharacter(C, viewportBounds, pivot, x, y, z, previewRot);
        if (StandaloneModels.Length > 0) {
            previewRot.Yaw -= 3600;
            DrawStandaloneModels(C, modelBounds, camLoc, pivot, x, previewRot);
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
    // The pawn render resolves the socket transform and draws visible attachments.
    if (HeldWeaponModel != none) {
        if (IsPreviewActorUsable(HeldWeaponModel)) {
            HeldWeaponModel.bHidden = false;
        } else {
            HeldWeaponModel = none;
        }
    }
    DrawPreviewActor(C, Pawn3D, viewportBounds, true);
    if (HeldWeaponModel != none) {
        if (IsPreviewActorUsable(HeldWeaponModel)) {
            HeldWeaponModel.bHidden = true;
        } else {
            HeldWeaponModel = none;
        }
    }

    if (ItemModels.Length > 0) {
        head = Pawn3D.GetBoneCoords('head');
        for (i = 0; i < ItemModels.Length; ++i) {
            if (!IsPreviewActorUsable(ItemModels[i])) {
                ItemModels[i] = none;
                continue;
            }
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

private function DrawStandaloneModels(
    Canvas C,
    PreviewBounds viewportBounds,
    vector cameraLocation,
    vector pivot,
    vector forward,
    rotator previewRot)
{
    local PreviewBounds cell;
    local BTGUI_ItemPreviewProp model;
    local int i, columns, rows;
    local float pullback, viewportLimit, radius, distance;
    local rotator modelRot;

    columns = Min(StandaloneModels.Length, 3);
    rows = (StandaloneModels.Length + columns - 1)/columns;
    cell.Width = viewportBounds.Width/columns;
    cell.Height = viewportBounds.Height/rows;
    pullback = FMax(0.0, cell.Width/(2.0*cell.Height) - 1.0)*Pawn3DPivot.X;
    // At 90 degrees horizontal FOV, fit the sphere inside 76% of the shorter viewport edge.
    viewportLimit = 0.76*FMin(1.0, cell.Height/cell.Width);
    for (i = 0; i < StandaloneModels.Length; ++i) {
        model = StandaloneModels[i].Model;
        if (!IsPreviewActorUsable(model)) {
            StandaloneModels[i].Model = none;
            continue;
        }
        cell.Left = viewportBounds.Left + (i - (i/columns)*columns)*cell.Width;
        cell.Top = viewportBounds.Top + (i/columns)*cell.Height;
        radius = StandaloneModels[i].Radius;
        if (radius > 0.0) {
            modelRot = previewRot;
            modelRot.Yaw -= 6000;
            // Third-person weapon meshes are authored for the hand socket.
            modelRot.Roll += 32768;
            distance = FMax(radius + 12.0, radius*Sqrt(1.0 + Square(viewportLimit))/viewportLimit);
            model.SetRotation(modelRot);
            model.SetLocation(cameraLocation + distance*forward - (StandaloneModels[i].CenterOffset >> modelRot));
        } else {
            model.SetRotation(previewRot);
            model.SetLocation(pivot + (StandaloneModels[i].Distance + pullback)*forward);
        }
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
        if (!IsPreviewActorUsable(ItemTrailers[i])) {
            ItemTrailers[i] = none;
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

    if (!IsPawnPreviewUsable()) {
        Pawn3D = none;
        ForgetPlayerItemReferences();
        return;
    }

    if (Pawn3D != none && bHasVisualPreview) {
        Pawn3D.ClearPreview();
        Pawn3D.LoopAnim(Pawn3D.IdleRestAnim, 1.0);
    }
    for (i = 0; i < ItemModels.Length; ++i) {
        if (IsPreviewActorUsable(ItemModels[i])) {
            ItemModels[i].Destroy();
        }
        ItemModels[i] = none;
    }
    for (i = 0; i < StandaloneModels.Length; ++i) {
        if (IsPreviewActorUsable(StandaloneModels[i].Model)) {
            StandaloneModels[i].Model.Destroy();
        }
        StandaloneModels[i].Model = none;
    }
    for (i = 0; i < ItemTrailers.Length; ++i) {
        if (IsPreviewActorUsable(ItemTrailers[i])) {
            ItemTrailers[i].Destroy();
        }
        ItemTrailers[i] = none;
    }
    if (IsPreviewActorUsable(HeldWeaponModel)) {
        Pawn3D.DetachFromBone(HeldWeaponModel);
        HeldWeaponModel.Destroy();
    }
    HeldWeaponModel = none;
    ItemModels.Length = 0;
    StandaloneModels.Length = 0;
    ItemTrailers.Length = 0;
    PreviewItemId = "";
    bHasVisualPreview = false;
    bShowingLoadout = false;
}

private function ForgetPlayerItemReferences()
{
    local int i;

    for (i = 0; i < ItemModels.Length; ++i) {
        ItemModels[i] = none;
    }
    for (i = 0; i < StandaloneModels.Length; ++i) {
        StandaloneModels[i].Model = none;
    }
    for (i = 0; i < ItemTrailers.Length; ++i) {
        ItemTrailers[i] = none;
    }
    HeldWeaponModel = none;
    ItemModels.Length = 0;
    StandaloneModels.Length = 0;
    ItemTrailers.Length = 0;
    PreviewItemId = "";
    bHasVisualPreview = false;
    bShowingLoadout = false;
}

final function bool ApplyPlayerItem(BTClient_ClientReplication.sPlayerItemClient item)
{
    if (!IsPawnPreviewUsable() || item.Id == "") {
        ClearPlayerItem();
        return false;
    }
    if (!bShowingLoadout && PreviewItemId == item.Id) {
        return bHasVisualPreview;
    }

    ClearPlayerItem();
    PreviewItemId = item.Id;
    bHasVisualPreview = BuildPlayerItemPreview(item);
    if (bHasVisualPreview) {
        UpdateAttachmentAnimation();
    }
    return bHasVisualPreview;
}

final function ApplyLoadout(out array<BTClient_ClientReplication.sPlayerItemClient> items)
{
    local int i;

    ClearPlayerItem();
    if (!IsPawnPreviewUsable()) {
        return;
    }
    bShowingLoadout = true;
    for (i = 0; i < items.Length; ++i) {
        if (items[i].bEnabled && !class'BTClient_ClientReplication'.static.IsVaultedItem(items[i].Access) && BuildPlayerItemPreview(items[i])) {
            bHasVisualPreview = true;
        }
    }
    if (bHasVisualPreview) {
        UpdateAttachmentAnimation();
    }
}

private function UpdateAttachmentAnimation()
{
    local name runAnim;

    runAnim = Pawn3D.MovementAnims[0];
    if ((HeldWeaponModel != none || ItemModels.Length > 0 || ItemTrailers.Length > 0) && Pawn3D.HasAnim(runAnim)) {
        Pawn3D.LoopAnim(runAnim, 1.0);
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
    if (ClassIsChildOf(source, class'Weapon')) {
        return BuildWeaponPreview(class<Weapon>(source), overlay);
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
        AddStandaloneModel(model, FMax(20.0, source.default.CollisionRadius*1.35));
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

private function AddStandaloneModel(BTGUI_ItemPreviewProp model, float distance, optional bool bFitBounds)
{
    local int index;
    local plane renderSphere;
    local vector center;

    index = StandaloneModels.Length;
    StandaloneModels.Length = index + 1;
    StandaloneModels[index].Model = model;
    StandaloneModels[index].Distance = distance;
    if (bFitBounds) {
        renderSphere = model.GetRenderBoundingSphere();
        center.X = renderSphere.X;
        center.Y = renderSphere.Y;
        center.Z = renderSphere.Z;
        StandaloneModels[index].CenterOffset = (center - model.Location) << model.Rotation;
        StandaloneModels[index].Radius = renderSphere.W;
    }
}

private function bool BuildWeaponPreview(class<Weapon> weaponClass, Material overlay)
{
    local PlayerController player;
    local Pawn sourcePawn;
    local BTGUI_ItemPreviewProp model;
    local class<Weapon> resolvedClass;
    local class<xWeaponAttachment> attachmentClass;
    local name idleAnim;

    if (weaponClass == class'Weapon') {
        player = PlayerController(Pawn3D.Owner);
        if (player != none) {
            sourcePawn = player.Pawn;
            if (Vehicle(sourcePawn) != none) {
                sourcePawn = Vehicle(sourcePawn).Driver;
            }
        }
        if (sourcePawn != none && sourcePawn.Weapon != none) {
            resolvedClass = sourcePawn.Weapon.Class;
            model = CreateWeaponModel(resolvedClass, overlay);
        }
        if (model == none) {
            resolvedClass = class'ShieldGun';
            model = CreateWeaponModel(resolvedClass, overlay);
        }
    } else {
        resolvedClass = weaponClass;
        model = CreateWeaponModel(resolvedClass, overlay);
    }

    if (model == none) {
        return false;
    }
    attachmentClass = class<xWeaponAttachment>(resolvedClass.default.AttachmentClass);
    if (bShowingLoadout && HeldWeaponModel == none && attachmentClass != none
        && model.Mesh == attachmentClass.default.Mesh
        && Pawn3D.AttachToBone(model, Pawn3D.GetWeaponBoneFor(none))) {
        HeldWeaponModel = model;
        model.SetRelativeLocation(attachmentClass.default.RelativeLocation);
        model.SetRelativeRotation(attachmentClass.default.RelativeRotation);
        idleAnim = Pawn3D.IdleRifleAnim;
        if (attachmentClass.default.bHeavy) {
            idleAnim = Pawn3D.IdleHeavyAnim;
        }
        if (Pawn3D.HasAnim(idleAnim)) {
            Pawn3D.LoopAnim(idleAnim, 1.0);
        }
    } else {
        AddStandaloneModel(model, 0.0, true);
    }
    return true;
}

private function BTGUI_ItemPreviewProp CreateWeaponModel(class<Weapon> weaponClass, Material overlay)
{
    local BTGUI_ItemPreviewProp model;

    model = CreateItemModel(weaponClass.default.AttachmentClass, overlay);
    if (model == none) {
        model = CreateItemModel(weaponClass, overlay);
    }
    return model;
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
