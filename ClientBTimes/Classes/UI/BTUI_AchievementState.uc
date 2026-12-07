//==============================================================================
// Copyright (C) 2009-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTUI_AchievementState extends CriticalEventPlus;

var() const Texture AchievementDefaultIcon;

static function string GetString(
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject
)
{
    local BTAchievementEventInfo eventInfo;

    eventInfo = BTAchievementEventInfo(OptionalObject);
    if (eventInfo == none) {
        return "";
    }

    return eventInfo.AchievementEvent.Title;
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
    local float cardX, cardY, cardWidth, cardHeight, iconPanelWidth;
    local float iconX, iconY, iconSize, textX, textWidth;
    local float textHeight, pointWidth, progressRatio, progressY, statusY, ratingLabelWidth;
    local float oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor, headerColor, effectColor, deltaColor;
    local int rankChange;
    local Font oldFont;
    local float scale;
    local string headerText, pointText, titleText, statusText;
    local Material achievementIcon;
    local BTClient_ClientReplication.sAchievementState achievement;
    local BTAchievementEventInfo eventInfo;

    eventInfo = BTAchievementEventInfo(OptionalObject);
    if (eventInfo == none) {
        XL = 0;
        YL = 0;
        return;
    }
    achievement = eventInfo.AchievementEvent;
    if (eventInfo.bRankingNotice && eventInfo.PreviousRank > 0 && eventInfo.CurrentRank > 0) {
        rankChange = eventInfo.CurrentRank - eventInfo.PreviousRank;
    }
    if (eventInfo.bRankingNotice && eventInfo.ShownAt < 0.0 && (rankChange != 0 || eventInfo.RatingChange != 0)) {
        eventInfo.ShownAt = eventInfo.Level.TimeSeconds;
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

    if (achievement.bEarned || achievement.Count == 0) {
        headerText = "ACCOLADE UNLOCKED";
        borderColor = C.MakeColor(44, 143, 114);
        headerColor = C.MakeColor(124, 233, 188);
    } else {
        headerText = "ACCOLADE PROGRESS";
        borderColor = C.MakeColor(53, 83, 107);
        headerColor = C.MakeColor(44, 203, 144);
    }

    if (eventInfo.bRankingNotice) {
        if (achievement.Count > 0) {
            headerText = "QUALIFICATION PROGRESS";
        } else if (eventInfo.PreviousRank == 0) {
            headerText = "RANK QUALIFIED";
        } else if (eventInfo.CurrentRank == eventInfo.PreviousRank) {
            headerText = "RATING UPDATED";
        } else {
            headerText = "RANK UPDATED";
        }
    }

    // Keep a consistent card footprint for earned and progress notifications.
    cardHeight = 132*scale;
    cardWidth = FMin(560*scale, C.ClipX*0.72);
    cardWidth = FMin(cardWidth, C.ClipX - 24*scale);
    cardX = (C.ClipX - cardWidth)*0.5;
    cardY = C.CurY;
    iconPanelWidth = FMin(104*scale, cardWidth*0.24);
    iconSize = FMin(72*scale, FMin(cardHeight - 28*scale, iconPanelWidth - 18*scale));
    iconX = cardX + (iconPanelWidth - iconSize)*0.5;
    iconY = cardY + (cardHeight - iconSize)*0.5;
    textX = cardX + iconPanelWidth + 14*scale;
    textWidth = cardX + cardWidth - textX - 14*scale;
    titleText = MessageString;
    if (titleText == "") {
        titleText = achievement.Title;
    }
    titleText = class'BTStaticUtils'.static.FitMessageText(C, titleText, textWidth);

    if (achievement.bEarned && achievement.Points > 0) {
        pointText = "+" $ string(achievement.Points) @ "pts";
        C.TextSize(pointText, pointWidth, textHeight);
        pointText = class'BTStaticUtils'.static.FitMessageText(C, pointText, FMin(textWidth, cardWidth*0.3));
        C.TextSize(pointText, pointWidth, textHeight);
    }

    effectColor = achievement.EffectColor;
    if (effectColor.A == 0) {
        effectColor = borderColor;
    }

    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = C.MakeColor(9, 30, 49);
    C.SetPos(cardX, cardY);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth, cardHeight, 0, 0, 1, 1);

    if (achievement.bEarned) {
        C.Style = 5;
        C.DrawColor = effectColor;
        C.SetPos(cardX + 2*scale, cardY + 2*scale);
        C.DrawTileClipped(Shader'Achievement_Effect', cardWidth - 4*scale, cardHeight - 4*scale, 0, 0, 110, 128);
    }

    // Match the achievement cards: keep the animated art in the icon column
    // and give the text a dark, readable surface.
    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = C.MakeColor(7, 23, 37);
    C.DrawColor.A = 220;
    C.SetPos(cardX + iconPanelWidth, cardY + 2*scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth - iconPanelWidth - 2*scale, cardHeight - 4*scale, 0, 0, 1, 1);

    achievementIcon = none;
    if (eventInfo.bRankingNotice) {
        achievementIcon = Texture'DossierRatingIcon';
    } else if (achievement.Icon != "") {
        achievementIcon = Material(DynamicLoadObject(achievement.Icon, class'Material', true));
    }
    if (achievementIcon == none) {
        achievementIcon = default.AchievementDefaultIcon;
    }

    if (achievementIcon != none) {
        C.Style = ERenderStyle.STY_Alpha;
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(iconX, iconY);
        C.DrawTileClipped(achievementIcon, iconSize, iconSize, 0, 0, achievementIcon.MaterialUSize(), achievementIcon.MaterialVSize());
    }

    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = headerColor;
    C.SetPos(textX, cardY + 15*scale);
    if (pointText != "") {
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, headerText, textWidth - pointWidth - 12*scale));
        C.DrawColor = C.MakeColor(255, 212, 92);
        C.SetPos(cardX + cardWidth - pointWidth - 14*scale, cardY + 15*scale);
        C.DrawTextClipped(pointText);
    } else {
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, headerText, textWidth));
    }

    C.DrawColor = C.MakeColor(244, 247, 250);
    C.SetPos(textX, cardY + 43*scale);
    C.DrawTextClipped(titleText);

    if (eventInfo.bRankingNotice && eventInfo.CurrentRank > 0) {
        C.DrawColor = C.MakeColor(193, 208, 222);
        C.TextSize("Rating ", ratingLabelWidth, textHeight);
        C.SetPos(textX, cardY + 68*scale);
        C.DrawTextClipped("Rating");
        if (eventInfo.RatingChange != 0) {
            deltaColor = class'BTStaticUtils'.default.PersonalBestColor;
            if (eventInfo.RatingChange < 0) {
                deltaColor = class'BTClient_Interaction'.default.TimeNegativeColor;
            }
            class'BTLevelCompletedMessage'.static.DrawProgressRating(
                C,
                textX + ratingLabelWidth,
                cardY + 68*scale + textHeight*0.5,
                eventInfo.Rating,
                eventInfo.RatingChange,
                eventInfo.Level.TimeSeconds - eventInfo.ShownAt,
                0.85,
                255,
                scale,
                deltaColor);
        } else {
            C.SetPos(textX + ratingLabelWidth, cardY + 68*scale);
            C.DrawTextClipped(class'BTStaticUtils'.static.FormatRatingHundredths(eventInfo.Rating));
        }
    }

    if (eventInfo.bRankingNotice && achievement.Count == 0) {
        if (eventInfo.CurrentRank == 0) {
            statusText = "Unranked";
        } else if (eventInfo.PreviousRank == 0) {
            statusText = "#" $ class'BTClient_Interaction'.static.Decimal(eventInfo.CurrentRank);
        } else {
            statusText = "#" $ class'BTClient_Interaction'.static.Decimal(eventInfo.CurrentRank);
        }
    } else if (achievement.bEarned) {
        statusText = "Completed";
    } else if (achievement.Count > 0) {
        statusText = string(Clamp(achievement.Progress, 0, achievement.Count)) $ " / " $ string(achievement.Count);
    } else {
        statusText = "In progress";
    }

    statusY = cardY + 95*scale;
    C.DrawColor = C.MakeColor(193, 208, 222);
    if (achievement.bEarned) {
        C.DrawColor = C.MakeColor(124, 233, 188);
    }
    if (rankChange != 0) {
        if (rankChange > 0) {
            deltaColor = class'BTClient_Interaction'.default.TimeNegativeColor;
        }
        C.TextSize("#0", pointWidth, textHeight);
        class'BTLevelCompletedMessage'.static.DrawProgressCount(
            C, textX, statusY + textHeight*0.5, eventInfo.CurrentRank, rankChange,
            eventInfo.Level.TimeSeconds - eventInfo.ShownAt, 0.85, 255, scale, "#", false, deltaColor);
    } else {
        C.SetPos(textX, statusY);
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, statusText, textWidth));
    }

    if (achievement.bEarned || achievement.Count > 0) {
        if (achievement.bEarned) {
            progressRatio = 1;
        } else {
            progressRatio = float(Clamp(achievement.Progress, 0, achievement.Count))/float(achievement.Count);
        }
        progressY = cardY + 117*scale;
        C.DrawColor = C.MakeColor(30, 59, 80);
        C.SetPos(textX, progressY);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', textWidth, 4*scale, 0, 0, 1, 1);

        C.DrawColor = C.MakeColor(44, 203, 144);
        C.SetPos(textX, progressY);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', textWidth*progressRatio, 4*scale, 0, 0, 1, 1);
    }

    DrawRewardBorder(C, cardX, cardY, cardWidth, cardHeight, scale, borderColor, eventInfo.Level.TimeSeconds);

    XL = cardWidth;
    YL = cardHeight;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
}

// Sample one continuous shader surface around the four edges.
static final function DrawRewardBorder(Canvas C, float x, float y, float w, float h, float scale, Color tint, float time)
{
    local float edge, u, v;
    local Material glow;

    edge = FMax(2.0, 3.0*scale);
    u = edge*110.0/w;
    v = edge*128.0/h;
    glow = Shader'Achievement_Effect';
    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = tint;
    C.DrawColor.A = byte(155.0 + 65.0*Sin(time*5.0));

    C.SetPos(x, y);
    C.DrawTileClipped(glow, w, edge, 0, 0, 110, v);
    C.SetPos(x, y + h - edge);
    C.DrawTileClipped(glow, w, edge, 0, 128 - v, 110, v);
    C.SetPos(x, y + edge);
    C.DrawTileClipped(glow, edge, h - 2*edge, 0, v, u, 128 - 2*v);
    C.SetPos(x + w - edge, y + edge);
    C.DrawTileClipped(glow, edge, h - 2*edge, 110 - u, v, u, 128 - 2*v);
}

defaultproperties
{
    Lifetime=8
    bComplexString=true
    bIsSpecial=true

    DrawColor=(B=10,G=10,R=10,A=200)
    FontSize=-2

    StackMode=SM_None
    PosY=0.6

    AchievementDefaultIcon=Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final'
}
