//==============================================================================
// Copyright (C) 2009-2026 Eliot Van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTUI_TrophyState extends BTClient_LocalMessage;

var() Texture TrophyDefaultIcon;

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
    oldCenter = C.bCenter;

    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;

    cardWidth = FMin(520, C.ClipX * 0.72);
    cardWidth = FMin(cardWidth, C.ClipX - 24);
    cardHeight = 104;
    cardX = (C.ClipX - cardWidth) * 0.5;
    cardY = FMax(16, FMin(default.PosY*C.ClipY - cardHeight*0.5, C.ClipY - cardHeight - 16));
    iconSize = FMin(68, cardHeight - 24);
    iconX = cardX + 18;
    iconY = cardY + (cardHeight - iconSize) * 0.5;
    textX = iconX + iconSize + 18;
    textWidth = cardX + cardWidth - textX - 16;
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
    C.SetPos(cardX + 1, cardY + 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth - 2, cardHeight - 2, 0, 0, 1, 1);

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = 26;
    C.SetPos(cardX + 3, cardY + 3);
    C.DrawTileClipped(Texture'BTScoreBoardBG', cardWidth - 6, cardHeight - 6, 0, 0, 256, 256);

    C.DrawColor = borderColor;
    C.DrawColor.A = 255;
    C.SetPos(cardX + 2, cardY + 2);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth - 4, 3, 0, 0, 1, 1);

    trophyIcon = default.TrophyDefaultIcon;
    if (trophyIcon != none) {
        C.Style = ERenderStyle.STY_Alpha;
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(iconX, iconY);
        C.DrawTileClipped(trophyIcon, iconSize, iconSize, 0, 0, trophyIcon.USize, trophyIcon.VSize);
    }

    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = headerColor;
    C.SetPos(textX, cardY + 16);
    C.DrawTextClipped("TROPHY COLLECTION");

    C.DrawColor = C.MakeColor(244, 247, 250);
    C.SetPos(textX, cardY + 42);
    C.DrawTextClipped(titleText);

    C.DrawColor = earnedColor;
    C.SetPos(textX, cardY + 72);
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
