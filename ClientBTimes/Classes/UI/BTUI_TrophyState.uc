//==============================================================================
// Copyright (C) 2009-2026 Eliot Van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTUI_TrophyState extends BTClient_LocalMessage;

var() const Texture TrophyDefaultIcon;

static function string GetString(
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject
)
{
    local BTTrophyEventInfo trophyInfo;

    trophyInfo = BTTrophyEventInfo(OptionalObject);
    if (trophyInfo == none) {
        return "";
    }

    return trophyInfo.TrophyEvent.Title;
}

static function RenderComplexMessage(
    Canvas C,
    out float XL,
    out float YL,
    optional String MessageString,
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject
)
{
    local float cardX, cardY, cardWidth, cardHeight;
    local float iconX, iconY, iconSize, textX, textWidth;
    local float oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor, panelColor, headerColor, earnedColor;
    local Font oldFont;
    local float scale;
    local string titleText;
    local Texture trophyIcon;
    local BTTrophyEventInfo trophyInfo;

    trophyInfo = BTTrophyEventInfo(OptionalObject);
    if (trophyInfo == none || trophyInfo.TrophyEvent.Title == "") {
        XL = 0;
        YL = 0;
        return;
    }

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    scale = class'BTClient_Resources'.static.GetNotificationHUDScale(C);
    oldCenter = C.bCenter;

    C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, Font'UT2003Fonts.jFontSmallText800x600', scale);
    C.bCenter = false;

    cardWidth = FMin(520*scale, C.ClipX * 0.72);
    cardWidth = FMin(cardWidth, C.ClipX - 24*scale);
    cardHeight = 104*scale;
    cardX = (C.ClipX - cardWidth) * 0.5;
    cardY = C.CurY;
    iconSize = FMin(68*scale, cardHeight - 24*scale);
    iconX = cardX + 18*scale;
    iconY = cardY + (cardHeight - iconSize) * 0.5;
    textX = iconX + iconSize + 18*scale;
    textWidth = cardX + cardWidth - textX - 16*scale;
    titleText = class'BTStaticUtils'.static.FitMessageText(C, trophyInfo.TrophyEvent.Title, textWidth);

    borderColor = C.MakeColor(44, 143, 114);
    panelColor = C.MakeColor(9, 30, 49);
    headerColor = C.MakeColor(175, 194, 212);
    earnedColor = C.MakeColor(124, 233, 188);

    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = borderColor;
    C.DrawColor.A = 230;
    C.SetPos(cardX, cardY);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth, cardHeight, 0, 0, 1, 1);

    C.DrawColor = panelColor;
    C.DrawColor.A = 244;
    C.SetPos(cardX + scale, cardY + scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth - 2*scale, cardHeight - 2*scale, 0, 0, 1, 1);

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = 26;
    C.SetPos(cardX + 3*scale, cardY + 3*scale);
    C.DrawTileClipped(Texture'BTScoreBoardBG', cardWidth - 6*scale, cardHeight - 6*scale, 0, 0, 256, 256);

    C.DrawColor = borderColor;
    C.DrawColor.A = 255;
    C.SetPos(cardX + 2*scale, cardY + 2*scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth - 4*scale, 3*scale, 0, 0, 1, 1);

    trophyIcon = default.TrophyDefaultIcon;
    if (trophyIcon != none) {
        C.Style = ERenderStyle.STY_Alpha;
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(iconX, iconY);
        C.DrawTileClipped(trophyIcon, iconSize, iconSize, 0, 0, trophyIcon.USize, trophyIcon.VSize);
    }

    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = headerColor;
    C.SetPos(textX, cardY + 16*scale);
    C.DrawTextClipped("TROPHY COLLECTION");

    C.DrawColor = C.MakeColor(244, 247, 250);
    C.SetPos(textX, cardY + 42*scale);
    C.DrawTextClipped(titleText);

    C.DrawColor = earnedColor;
    C.SetPos(textX, cardY + 72*scale);
    C.DrawTextClipped("MASTER TROPHY EARNED");

    XL = cardWidth;
    YL = cardHeight;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
}

defaultproperties
{
    Lifetime=8
    bComplexString=true
    bIsSpecial=true
    DrawColor=(B=10,G=10,R=10,A=200)
    FontSize=-2
    PosY=0.6
    StackMode=SM_None
    TrophyDefaultIcon=Texture'CompetitorTrophyIcon'
}
