// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_OutlineActionIcon extends GUIImage;

enum EOutlineActionIcon
{
    OAI_Reset,
    OAI_SetCheckpoint,
    OAI_ClearCheckpoint,
    OAI_RestoreCheckpoint,
    OAI_Hub,
    OAI_RankedRecords,
    OAI_Play,
    OAI_MedalTarget
};

var() EOutlineActionIcon ActionIcon;
var() GUIButton TargetButton;

private function float GetSourceX()
{
    switch (ActionIcon) {
        case OAI_Reset:
            return 0;
        case OAI_SetCheckpoint:
            return 64;
        case OAI_ClearCheckpoint:
            return 128;
        case OAI_RestoreCheckpoint:
            return 192;
        case OAI_Hub:
            return 256;
        case OAI_RankedRecords:
            return 320;
    }

    return 0;
}

function bool InternalOnPreDraw(Canvas C)
{
    local float iconSize, iconInset, buttonWidth, buttonHeight, captionWidth, captionHeight;

    if (TargetButton == none || !TargetButton.bVisible) {
        return false;
    }

    buttonWidth = TargetButton.ActualWidth();
    buttonHeight = TargetButton.ActualHeight();
    if (ActionIcon == OAI_SetCheckpoint) {
        iconSize = FMin(20.0, FMin(buttonHeight*0.62, buttonWidth*0.18));
    } else {
        iconSize = FMin(26.0, FMin(buttonHeight*0.75, buttonWidth*0.22));
    }
    if (iconSize < 8.0) {
        return false;
    }

    if (ActionIcon == OAI_SetCheckpoint) {
        iconInset = FClamp(buttonHeight*0.16, 4.0, 7.0);
    } else {
        iconInset = FClamp(buttonHeight*0.22, 7.0, 10.0);
    }
    if (ActionIcon == OAI_MedalTarget && TargetButton.Style != none) {
        TargetButton.Style.TextSize(C, TargetButton.MenuState, TargetButton.Caption,
            captionWidth, captionHeight, TargetButton.FontScale);
        iconInset = (buttonWidth - captionWidth)*0.5 - iconSize - 10.0;
        if (iconInset < 6.0) {
            iconSize = 0.0;
        }
    }
    SetPosition(
        TargetButton.ActualLeft() + iconInset,
        TargetButton.ActualTop() + (buttonHeight - iconSize)*0.5,
        iconSize,
        iconSize,
        true
    );
    return true;
}

function bool InternalOnDraw(Canvas C)
{
    local float width, height, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor;
    local Texture actionSheet;

    if (TargetButton == none || !TargetButton.bVisible) {
        return true;
    }

    width = ActualWidth();
    height = ActualHeight();
    if (width < 2.0 || height < 2.0) {
        return true;
    }

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(width, height);
    C.Style = 5;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(0, 0);

    if (ActionIcon == OAI_Play) {
        C.DrawTileClipped(
            class'BTClient_Resources'.default.TrialActionIcon,
            width,
            height,
            0,
            0,
            64,
            64
        );
    } else if (ActionIcon == OAI_MedalTarget) {
        C.DrawTileClipped(Texture'DossierAccoladesIcon', width, height, 0, 0, 64, 64);
    } else if (ActionIcon == OAI_SetCheckpoint) {
        C.DrawColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        C.DrawTileClipped(
            Texture'CheckpointDiscIcon',
            width,
            height,
            0,
            0,
            64,
            64
        );
    } else {
        actionSheet = class'BTClient_Resources'.default.TrialActionIcons;
        C.DrawColor = class'BTStaticUtils'.default.MutedIconColor;
        if (ActionIcon == OAI_ClearCheckpoint || ActionIcon == OAI_RestoreCheckpoint) {
            C.DrawColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        }
        C.DrawTileClipped(actionSheet, width, height, GetSourceX(), 0, 64, 64);
    }

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

defaultproperties
{
    bAcceptsInput=false
    bMouseOverSound=false
    bBoundToParent=true
    bScaleToParent=true
    bVisible=true
    Image=none
    ImageStyle=ISTY_Scaled
    ImageRenderStyle=MSTY_Alpha
    RenderWeight=0.90
    OnPreDraw=InternalOnPreDraw
    OnDraw=InternalOnDraw
}
