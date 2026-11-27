class BTGUI_MedalStack extends GUIImage;

var private int MedalMask;
var() Color IconTint;

function SetMedalMask(int medalMask)
{
    MedalMask = medalMask & 0x7F;
    SetVisibility(MedalMask != 0);
}

function AddMedal(int medalIndex)
{
    if (medalIndex < 1 || medalIndex > 7) {
        return;
    }

    MedalMask = MedalMask | (1 << (medalIndex - 1));
    SetVisibility(true);
}

function ClearMedals()
{
    SetMedalMask(0);
}

function SetMedalByName(string medalName)
{
    ClearMedals();
    AddMedalByName(medalName);
}

function AddMedalByName(string medalName)
{
    AddMedal(MedalIndex(medalName));
}

function bool HasMedals()
{
    return MedalMask != 0;
}

private function int MedalIndex(string medalName)
{
    if (medalName ~= "Sapphire") {
        return 1;
    }
    if (medalName ~= "Iron") {
        return 2;
    }
    if (medalName ~= "Copper") {
        return 3;
    }
    if (medalName ~= "Bronze") {
        return 4;
    }
    if (medalName ~= "Silver") {
        return 5;
    }
    if (medalName ~= "Gold") {
        return 6;
    }
    if (medalName ~= "Dev") {
        return 7;
    }
    return 0;
}

function bool InternalOnDraw(Canvas C)
{
    local int i, count;
    local float width, height, gap, totalAspect, iconHeight, iconWidth, availableWidth, drawX, drawY;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local Texture medal;

    if (!bVisible || MedalMask == 0) {
        return true;
    }

    width = ActualWidth();
    height = ActualHeight();
    if (width <= 0.0 || height <= 0.0) {
        return true;
    }

    for (i = 1; i < 8; ++i) {
        if ((MedalMask & (1 << (i - 1))) != 0) {
            medal = class'BTClient_Resources'.default.MedalIcons[i];
            if (medal != none && medal.MaterialVSize() > 0) {
                ++count;
                totalAspect += float(medal.MaterialUSize())/medal.MaterialVSize();
            }
        }
    }
    if (count == 0 || totalAspect <= 0.0) {
        return true;
    }

    gap = FMin(4.0, height*0.12);
    availableWidth = width - gap*(count - 1);
    iconHeight = FMin(height, availableWidth/totalAspect);
    if (iconHeight <= 0.0) {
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
    oldFont = C.Font;
    oldCenter = C.bCenter;

    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(width, height);
    C.Style = 5;
    C.DrawColor = IconTint;
    drawX = (width - iconHeight*totalAspect - gap*(count - 1))*0.5;
    drawY = (height - iconHeight)*0.5;
    for (i = 1; i < 8; ++i) {
        if ((MedalMask & (1 << (i - 1))) != 0) {
            medal = class'BTClient_Resources'.default.MedalIcons[i];
            if (medal != none && medal.MaterialVSize() > 0) {
                iconWidth = iconHeight*float(medal.MaterialUSize())/medal.MaterialVSize();
                C.SetPos(drawX, drawY);
                C.DrawTileClipped(medal, iconWidth, iconHeight, 0, 0,
                    medal.MaterialUSize(), medal.MaterialVSize());
                drawX += iconWidth + gap;
            }
        }
    }

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
    return true;
}

defaultproperties
{
    bAcceptsInput=false
    bMouseOverSound=false
    bVisible=false
    IconTint=(R=255,G=255,B=255,A=255)
    Image=none
    ImageStyle=ISTY_Scaled
    ImageRenderStyle=MSTY_Alpha
    OnDraw=InternalOnDraw
    RenderWeight=0.2
}
