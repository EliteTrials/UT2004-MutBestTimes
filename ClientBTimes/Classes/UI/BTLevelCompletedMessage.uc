// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTLevelCompletedMessage extends Object
    dependson(BTLevelCompletionEventInfo);

var Color CheckpointRecapColor;

static final function string GetConsoleText(
    BTLevelCompletionEventInfo.sLevelCompletion completion,
    string playerName)
{
    local string outcome, message, timeText;

    switch (completion.Outcome) {
        case LCO_NewRecord:
            outcome = "Record set";
            break;

        case LCO_PersonalBest:
            outcome = "Personal best";
            break;

        case LCO_PersonalTie:
            outcome = "Personal best tied";
            break;

        case LCO_RecordTie:
            outcome = "Record tied";
            break;

        case LCO_Checkpoint:
            outcome = "Checkpoint";
            break;

        default:
            outcome = "Completed";
            break;
    }

    if (playerName != "") {
        message = playerName $ " - ";
    }
    message = message $ completion.LevelName $ " - " $ outcome;

    if (completion.FinishTime >= 0.0) {
        timeText = class'BTClient_Interaction'.static.FormatTimeCompact(completion.FinishTime);
        message = message $ " - " $ timeText;
    }
    if (completion.Rank > 0) {
        message = message $ " (#" $ string(completion.Rank) $ ")";
    }

    return Repl(message, "|", "/");
}

static final function float Draw(Canvas C, BTLevelCompletionEventInfo eventInfo, float y, float scale)
{
    local BTLevelCompletionEventInfo.sLevelCompletion completion;
    local Font oldFont, detailFont, titleFont;
    local Color oldColor, titleColor, detailColor, deltaColor;
    local float oldX, oldY, oldYL, width, height, iconWidth, iconHeight, x, opacity;
    local float elapsed, remaining, flash;
    local byte oldStyle, noticeAlpha;
    local int fontIndex;
    local bool bOldCenter, bOldForceAlpha, bPersonalBest;
    local string title, label, recap;
    local Texture icon;

    completion = eventInfo.Completion;
    elapsed = eventInfo.Level.TimeSeconds - eventInfo.StartedAt;
    remaining = eventInfo.ExpiresAt - eventInfo.Level.TimeSeconds;
    opacity = FClamp(elapsed/0.08, 0.0, 1.0)*FClamp(remaining/0.6, 0.0, 1.0);
    flash = FClamp(1.0 - elapsed/0.24, 0.0, 1.0)*opacity;
    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    bOldCenter = C.bCenter;
    bOldForceAlpha = C.bForceAlpha;

    C.Style = 5;
    C.bCenter = false;
    // The canvas forced-alpha path can ignore the fade for HUD text and tiles.
    C.bForceAlpha = false;
    noticeAlpha = byte(255.0*opacity);

    fontIndex = Clamp(class'BTClient_Interaction'.static.GetFontSize(C) - 2, 0, 5);
    titleFont = class'BTClient_Resources'.static.GetHUDTextFont(fontIndex, scale);
    detailFont = class'BTClient_Resources'.static.GetHUDTextFont(fontIndex + 1, scale);
    if (titleFont == detailFont) {
        titleFont = class'BTClient_Resources'.static.GetHUDTextFont(Max(0, fontIndex - 1), scale);
    }
    C.Font = titleFont;
    title = "Completed" @ completion.LevelName;
    if (eventInfo.PlayerName != "") {
        title = eventInfo.PlayerName @ title;
    }
    if (completion.Outcome == LCO_Checkpoint || completion.FinishTime < 0.0) {
        title = completion.LevelName;
    }
    title = class'BTStaticUtils'.static.FitMessageText(C, title, C.ClipX*0.72);
    C.TextSize(title, width, height);
    iconHeight = height*1.5;
    iconWidth = iconHeight*2.0;
    x = (C.ClipX - width - iconWidth - 8.0*scale)*0.5;
    titleColor = class'HUD'.default.WhiteColor;
    titleColor.A = noticeAlpha;
    if (flash > 0.0) {
        C.DrawColor = C.MakeColor(205, 231, 255, byte(112.0*flash));
        C.SetPos(x - 10.0*scale, y - 4.0*scale);
        C.DrawTileClipped(Texture'HudContent.Generic.HUD', width + iconWidth + 28.0*scale, height + 8.0*scale, 168, 211, 166, 44);
    }
    C.DrawColor = titleColor;

    if (completion.Medal > 0) {
        class'BTStaticUtils'.static.DrawRecordMedals(C, 1 << (completion.Medal - 1),
            x, y + (height - iconHeight)*0.5, iconWidth, iconHeight, titleColor, 0, true);
    } else {
        icon = Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final';
        if (completion.Outcome == LCO_Checkpoint) {
            icon = Texture'CheckpointDiscIcon';
            C.DrawColor = class'BTClient_Resources'.default.MapCheckpointDiscColor;
            C.DrawColor.A = noticeAlpha;
        } else if (completion.Outcome == LCO_PersonalBest) {
            icon = Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Single';
        }
        C.SetPos(x + iconWidth - iconHeight, y + (height - iconHeight)*0.5);
        C.DrawTileClipped(icon, iconHeight, iconHeight, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
    }
    C.DrawColor = titleColor;
    C.SetPos(x + iconWidth + 8.0*scale, y);
    C.DrawTextClipped(title);
    y += height + 4.0*scale;

    C.Font = detailFont;
    detailColor = class'BTClient_Interaction'.default.TimePrimaryColor;
    switch (completion.Outcome) {
        case LCO_NewRecord:
            label = "New Record";
            break;

        case LCO_PersonalBest:
            label = class'BTStaticUtils'.default.PersonalBestLabel;
            detailColor = class'BTStaticUtils'.default.PersonalBestColor;
            break;

        case LCO_PersonalTie:
            label = "Personal Best Tied";
            detailColor = class'BTStaticUtils'.default.PersonalBestColor;
            break;

        case LCO_RecordTie:
            label = "Record Tied";
            break;
    }
    DrawRow(C, label, detailColor, noticeAlpha, y, scale);
    if (completion.Rank > 0 && completion.Outcome == LCO_PersonalBest) {
        if (completion.RankGain > 0) {
            y += DrawProgressCount(C, C.ClipX*0.5, y, completion.Rank, -completion.RankGain,
                eventInfo.Level.TimeSeconds - eventInfo.StartedAt, 0.85, noticeAlpha, scale, "#", true) + 2.0*scale;
        } else {
            DrawRow(C, "#" $ completion.Rank, class'HUD'.default.WhiteColor, noticeAlpha, y, scale);
        }
    }
    if (completion.FinishTime >= 0.0) {
        bPersonalBest = completion.Outcome == LCO_PersonalBest || completion.Outcome == LCO_PersonalTie;
        if (completion.Outcome == LCO_Checkpoint) {
            detailColor = class'BTClient_Resources'.default.MapCheckpointDiscColor;
        } else if (completion.Outcome == LCO_PersonalTie || completion.Outcome == LCO_RecordTie) {
            detailColor = C.MakeColor(160, 160, 160, 255);
        } else if (completion.bUsedCheckpoint) {
            detailColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        } else if (completion.TimeDelta > 0.0) {
            detailColor = class'BTClient_Interaction'.default.TimeNegativeColor;
        } else {
            detailColor = class'BTStaticUtils'.static.GetHUDRecordTimeColor(completion.Rank, completion.bUsedCheckpoint, bPersonalBest);
        }
        DrawTimeRow(C, class'BTClient_Interaction'.static.FormatTimeCompact(completion.FinishTime),
            detailColor, noticeAlpha, C.ClipX*0.5, y, scale, completion.bUsedCheckpoint && completion.Outcome != LCO_Checkpoint);
    }
    if (completion.TimeDelta != 0.0) {
        if (completion.TimeDelta > 0.0) {
            deltaColor = class'BTClient_Interaction'.default.TimeNegativeColor;
        } else {
            deltaColor = class'BTClient_Interaction'.default.TimeCheckColor;
        }
        DrawTimeRow(C, class'BTClient_Interaction'.static.FormatTimeInverted(-completion.TimeDelta), deltaColor, noticeAlpha, C.ClipX*0.5, y, scale);
    }
    if (completion.Respawns > 0) {
        recap = string(completion.Checkpoints) @ Eval(completion.Checkpoints == 1, "checkpoint", "checkpoints")
            @ "and" @ completion.Respawns @ Eval(completion.Respawns == 1, "respawn", "respawns");
        DrawRow(C, recap, default.CheckpointRecapColor, noticeAlpha, y, scale);
    }

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.bForceAlpha = bOldForceAlpha;
    C.bCenter = bOldCenter;
    C.CurYL = oldYL;
    C.SetPos(oldX, oldY);
    return y;
}

private static function DrawTimeRow(
    Canvas C, string timeText, Color tint, byte opacity, float centerX, out float y, float scale,
    optional bool bCheckpoint)
{
    local float width, height, x, iconSize;

    tint.A = opacity;
    class'BTClient_Interaction'.static.RecordTimeTextSize(C, timeText, width, height,,, scale);
    x = centerX - width*0.5;
    if (bCheckpoint) {
        iconSize = height*1.25;
        x -= (iconSize + 6.0*scale)*0.5;
    }
    class'BTClient_Interaction'.static.DrawRecordTimeText(C, x, y, timeText, tint, 0.0, 0.0, false, false, scale);
    if (bCheckpoint) {
        C.Style = 5;
        C.DrawColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        C.DrawColor.A = opacity;
        C.SetPos(x + width + 6.0*scale, y + (height - iconSize)*0.5);
        C.DrawTileClipped(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);
    }
    y += height + 2.0*scale;
}

private static function DrawRow(Canvas C, string text, Color tint, byte opacity, out float y, float scale)
{
    local float width, height;

    if (text == "") {
        return;
    }

    C.TextSize(text, width, height);
    tint.A = opacity;
    C.DrawColor = tint;
    C.SetPos((C.ClipX - width)*0.5, y);
    C.DrawTextClipped(text);
    y += height + 2.0*scale;
}

static final function float DrawProgressCount(
    Canvas C,
    float x,
    float y,
    int total,
    int change,
    float elapsed,
    float duration,
    byte opacity,
    float scale,
    optional string prefix,
    optional bool bCentered,
    optional Color deltaColor)
{
    local float progress, width, gainWidth, height, pulse, sinceSettled;
    local int displayedTotal;
    local string totalText, gainText;
    local Color oldColor;
    local byte oldStyle;

    sinceSettled = elapsed - duration;
    progress = FClamp(elapsed/duration, 0.0, 1.0);
    displayedTotal = total - change + int(change*progress);
    totalText = prefix $ class'BTClient_Interaction'.static.Decimal(displayedTotal);
    gainText = Eval(change < 0, "-", "+") $ int(Abs(change));

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    C.Style = 5;
    C.TextSize(totalText, width, height);
    if (bCentered) {
        C.TextSize(gainText, gainWidth, height);
        x -= (width + gainWidth + 6.0*scale)*0.5;
    } else {
        y -= height*0.5;
    }

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = opacity;
    C.SetPos(x, y);
    C.DrawTextClipped(totalText);
    if (sinceSettled >= 0.0) {
        pulse = FClamp(1.0 - sinceSettled/0.28, 0.0, 1.0);
        if (deltaColor.A == 0) {
            deltaColor = class'BTStaticUtils'.default.PersonalBestColor;
        }
        C.DrawColor = deltaColor;
        C.DrawColor.A = opacity;
        C.DrawColor.R = Min(255, deltaColor.R + int(95.0*pulse));
        C.DrawColor.B = Min(255, deltaColor.B + int(65.0*pulse));
        C.SetPos(x + width + 6.0*scale, y);
        C.DrawTextClipped(gainText);
    }

    C.DrawColor = oldColor;
    C.Style = oldStyle;
    return height;
}

static final function float DrawProgressRating(
    Canvas C,
    float x,
    float y,
    int total,
    int change,
    float elapsed,
    float duration,
    byte opacity,
    float scale,
    optional Color deltaColor)
{
    local float progress, width, height, pulse, sinceSettled;
    local int displayedTotal;
    local string totalText, gainText;
    local Color oldColor;
    local byte oldStyle;

    sinceSettled = elapsed - duration;
    progress = FClamp(elapsed/duration, 0.0, 1.0);
    displayedTotal = total - change + int(change*progress);
    totalText = class'BTStaticUtils'.static.FormatRatingHundredths(displayedTotal);
    gainText = class'BTStaticUtils'.static.FormatRatingHundredths(change, true);

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    C.Style = 5;
    C.TextSize(totalText, width, height);
    y -= height*0.5;

    C.DrawColor = oldColor;
    C.DrawColor.A = opacity;
    C.SetPos(x, y);
    C.DrawTextClipped(totalText);
    if (sinceSettled >= 0.0) {
        pulse = FClamp(1.0 - sinceSettled/0.28, 0.0, 1.0);
        if (deltaColor.A == 0) {
            deltaColor = class'BTStaticUtils'.default.PersonalBestColor;
        }
        C.DrawColor = deltaColor;
        C.DrawColor.A = opacity;
        C.DrawColor.R = Min(255, deltaColor.R + int(95.0*pulse));
        C.DrawColor.B = Min(255, deltaColor.B + int(65.0*pulse));
        C.SetPos(x + width + 6.0*scale, y);
        C.DrawTextClipped(gainText);
    }

    C.DrawColor = oldColor;
    C.Style = oldStyle;
    return height;
}

// Taken from the canvas class. Changed to a different texture
final static function DrawHorizontal( Canvas C, float Y, float width )
{
    local float cx,cy;

    CX = C.CurX; CY = C.CurY;
    C.CurY = Y;
    C.DrawTile(Texture'ucgeneric.solidcolours.Black', width, 2, 0, 0, 2, 2);
    C.CurX = CX; C.CurY = CY;
}

// Taken from the canvas class. Changed to a different texture
final static function DrawVertical( Canvas C, float X, float height )
{
    local float cX,cY;

    CX = C.CurX; CY = C.CurY;
    C.CurX = X;
    C.DrawTile(Texture'ucgeneric.solidcolours.Black', 2, height, 0, 0, 2, 2);
    C.CurX = CX; C.CurY = CY;
}

defaultproperties
{
    CheckpointRecapColor=(R=181,G=205,B=224,A=255)
}
