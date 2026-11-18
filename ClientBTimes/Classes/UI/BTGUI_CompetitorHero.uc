//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CompetitorHero extends BTGUI_TabBase;

var automated BTGUI_PreviewCanvas PreviewCanvas;
var automated BTGUI_PawnPreviewComponent PawnPreview;
var automated GUIImage StatsCanvas;

var private BTClient_CompetitorStatsReplicationInfo StatsReplication;
var private float LastStatsRequestTime;

event Free()
{
    if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }

    StatsReplication = none;
    super.Free();
}

function PostInitPanel()
{
    super.PostInitPanel();
    StatsReplication = class'BTClient_CompetitorStatsReplicationInfo'.static.GetRep(PlayerOwner());
}

private function RequestStats()
{
    StatsReplication = class'BTClient_CompetitorStatsReplicationInfo'.static.GetRep(PlayerOwner());
    if (StatsReplication != none) {
        StatsReplication.ServerRequestStats();
    }

    LastStatsRequestTime = PlayerOwner().Level.TimeSeconds;
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);

    if (bShow) {
        if (PawnPreview != none) {
            PawnPreview.InitPawn3D();
        }

        LastStatsRequestTime = -2.0;
        RequestStats();
    } else if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
}

private function DrawSectionHeading(Canvas C, float X, float Y, float Width, string Caption)
{
    C.DrawColor = #0xFFD45CFF;
    C.SetPos(X, Y);
    C.DrawTextClipped(Caption);

    C.DrawColor = #0x24658CFF;
    C.SetPos(X, Y + 18);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, 2, 0, 0, 1, 1);
}

private function DrawStatCard(Canvas C, float X, float Y, float Width, float Height, string Caption, string Value, optional Material Icon)
{
    local float iconSize, valueX, valueY, oldClipX;

    C.DrawColor = #0x071C30E8;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, Height, 0, 0, 1, 1);

    C.DrawColor = #0x2079A8FF;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 3, Height, 0, 0, 1, 1);

    C.DrawColor = #0xB8C8D8FF;
    C.SetPos(X + 10, Y + 5);
    C.DrawTextClipped(Caption);

    valueX = X + 10;
    valueY = Y + 21;
    if (Icon != none) {
        iconSize = Height - 4;
        oldClipX = C.ClipX;
        C.ClipX = FMin(oldClipX, X + Width - iconSize - 12);
    }

    C.DrawColor = #0xFFE17AFF;
    C.SetPos(valueX, valueY);
    C.DrawTextClipped(Value);

    if (Icon != none) {
        C.ClipX = oldClipX;
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(X + Width - iconSize - 4, Y + (Height - iconSize) * 0.5);
        C.DrawTileClipped(Icon, iconSize, iconSize, 0, 0, 128, 128);
    }
}

private function DrawServerRankBadge(Canvas C, float X, float Y, float Width, float Height, int Rank, int RankedPlayersCount)
{
    local float textWidth, textHeight;
    local int topPercent;
    local string rankText, percentText;

    C.DrawColor = #0x0A2537F2;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, Height, 0, 0, 1, 1);

    C.DrawColor = #0x287C9BFF;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, 1, 0, 0, 1, 1);
    C.SetPos(X, Y + Height - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, 1, 0, 0, 1, 1);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 3, Height, 0, 0, 1, 1);
    C.SetPos(X + Width - 1, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, Height, 0, 0, 1, 1);

    C.DrawColor = #0x9EC5D6FF;
    C.SetPos(X + 11, Y + 5);
    C.DrawTextClipped("TRIAL RANK");

    C.TextSize("SERVER", textWidth, textHeight);
    C.DrawColor = #0x63CDB5FF;
    C.SetPos(X + Width - textWidth - 12, Y + 5);
    C.DrawTextClipped("SERVER");

    if (Rank > 0) {
        rankText = "TOP #" $ string(Rank);
        if (RankedPlayersCount > 0) {
            topPercent = (Rank * 100 - 1) / RankedPlayersCount + 1;
            topPercent = Min(topPercent, 100);
            percentText = "TOP " $ string(topPercent) $ "%";
        }
    } else {
        rankText = "UNRANKED";
    }

    C.DrawColor = #0xFFD45CFF;
    C.SetPos(X + 11, Y + 21);
    C.DrawTextClipped(rankText);

    if (percentText != "") {
        C.TextSize(percentText, textWidth, textHeight);
        C.DrawColor = #0x9EC5D6FF;
        C.SetPos(X + Width - textWidth - 12, Y + 21);
        C.DrawTextClipped(percentText);
    }
}

private function string RatingText(float Rating)
{
    return string(int(Rating * 100.0) / 100.0);
}

function bool InternalOnDrawStats(Canvas C)
{
    local float width, height, textWidth, textHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local float columnWidth, cardHeight, leftX, rightX, y, value;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local string playerName, message;
    local PlayerReplicationInfo PRI;

    width = StatsCanvas.ActualWidth();
    height = StatsCanvas.ActualHeight();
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

    C.SetOrigin(StatsCanvas.ActualLeft(), StatsCanvas.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;

    C.DrawColor = #0x06182BEF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);

    C.DrawColor = #0x0C4770F5;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 30, 0, 0, 1, 1);

    C.DrawColor = #0x46A7D7B8;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 29);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(width - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(0, height - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);

    PRI = PlayerOwner().PlayerReplicationInfo;
    if (PRI != none) {
        playerName = PRI.PlayerName;
    } else {
        playerName = "Competitor";
    }

    C.TextSize("BESTTIMES CARD", textWidth, textHeight);
    C.DrawColor = #0xEDF5FCFF;
    C.SetPos((width - textWidth) * 0.5, (30 - textHeight) * 0.5);
    C.DrawTextClipped("BESTTIMES CARD");
    C.DrawColor = #0xF2F6FCFF;
    C.SetPos(12, 38);
    C.DrawTextClipped(playerName);

    if (StatsReplication == none || !StatsReplication.Stats.bReady) {
        message = "Loading competitor statistics...";
        C.DrawColor = #0xC8D9E8FF;
        C.SetPos(12, 70);
        C.DrawTextClipped(message);
    } else {
        columnWidth = (width - 42) * 0.5;
        leftX = 12;
        rightX = leftX + columnWidth + 18;
        cardHeight = FMax(34, FMin(46, (height - 165) / 9));

        y = 62;
        DrawSectionHeading(C, leftX, y, columnWidth, "RANKED STANDING");
        y += 26;
        DrawServerRankBadge(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            StatsReplication.Stats.OverallRank,
            StatsReplication.Stats.RankedPlayersCount
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Competitor Rating", RatingText(StatsReplication.Stats.Rating));
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Ranked Personal Bests", string(StatsReplication.Stats.RankedRecords));
        y += cardHeight + 5;
        DrawStatCard(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            "Record Stars (Top Times)",
            string(StatsReplication.Stats.NumberOneRecords),
            Texture'TopRecordIcon'
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Total Personal Bests", string(StatsReplication.Stats.PersonalRecords));
        y += cardHeight + 12;

        DrawSectionHeading(C, leftX, y, columnWidth, "TRIAL CAREER");
        y += 26;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Solo Completions", string(StatsReplication.Stats.SoloFinishes));
        y += cardHeight + 5;
        DrawStatCard(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            "Objectives Completed",
            string(StatsReplication.Stats.Objectives),
            Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final'
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Records Hijacked", string(StatsReplication.Stats.Hijacks));
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Map Sessions", string(StatsReplication.Stats.RoundsPlayed));

        y = 62;
        DrawSectionHeading(C, rightX, y, columnWidth, "PROGRESSION");
        y += 26;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Level", string(StatsReplication.Stats.Level));
        y += cardHeight + 5;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Total Experience", class'BTClient_Interaction'.static.Decimal(StatsReplication.Stats.Experience));
        y += cardHeight + 5;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Liandri Credits", class'BTClient_Interaction'.static.Decimal(StatsReplication.Stats.Currency), class'BTClient_Resources'.default.CurrencyIcon);
        y += cardHeight + 5;
        value = StatsReplication.Stats.PlayHours;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Hours Played", string(int(value)) $ " hours");
        y += cardHeight + 12;

        DrawSectionHeading(C, rightX, y, columnWidth, "ACCOLADES");
        y += 26;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Accolades Earned", string(StatsReplication.Stats.Accolades));
        y += cardHeight + 5;
        DrawStatCard(
            C,
            rightX,
            y,
            columnWidth,
            cardHeight,
            "Accolade Points",
            string(StatsReplication.Stats.AccoladePoints),
            class'BTClient_Resources'.default.AccoladePointsIcon
        );
        y += cardHeight + 5;
        DrawStatCard(
            C,
            rightX,
            y,
            columnWidth,
            cardHeight,
            "Trophies Held",
            string(StatsReplication.Stats.Trophies),
            class'BTClient_Resources'.default.CompetitorTrophyIcon
        );
    }

    if ((StatsReplication == none || !StatsReplication.Stats.bReady)
        && PlayerOwner().Level.TimeSeconds - LastStatsRequestTime >= 2.0) {
        RequestStats();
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

#include classes/BTColorHashUtil.uci

defaultproperties
{
    bAcceptsInput=true
    bTabStop=true

    Begin Object class=BTGUI_PreviewCanvas name=oPreviewCanvas
        WinWidth=0.340000
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="COMPETITOR"
    End Object
    PreviewCanvas=oPreviewCanvas

    Begin Object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinWidth=0.340000
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
    End Object
    PawnPreview=oPawnPreview

    Begin Object class=GUIImage name=oStatsCanvas
        WinWidth=0.635000
        WinHeight=0.94
        WinLeft=0.355000
        WinTop=0.010000
        bBoundToParent=true
        bScaleToParent=true
        Image=none
        ImageColor=(R=255,G=255,B=255,A=0)
        ImageRenderStyle=MSTY_Alpha
        ImageStyle=ISTY_Stretched
        OnDraw=InternalOnDrawStats
    End Object
    StatsCanvas=oStatsCanvas
}
