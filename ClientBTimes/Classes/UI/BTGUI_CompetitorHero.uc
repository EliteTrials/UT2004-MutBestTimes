//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CompetitorHero extends BTGUI_TabBase;

var private const string MedalTierLabels[7];
var private array<BTGUI_StatCard> StatCards;
var private int CardCount;
var private BTGUI_StatCard SelectedCard;

var automated BTGUI_SectionPanel PreviewCanvas;
var automated BTGUI_PawnPreviewComponent PawnPreview;
var automated GUIImage StatsCanvas;
var private automated GUIButton MedalTargetButton;
var private automated GUIButton DiscordButton;
var private automated GUIButton PlayerLinkButton;

var private BTClient_ClientReplication StatsClient;
var private float LastStatsRequestTime, StatsLoadingSince;

private function PlaceCard(float x, float y, float width, float height, string label, string value)
{
    local BTGUI_StatCard card;

    card = StatCards[CardCount++];
    card.StatLabel = label;
    card.StatValue = value;
    card.SetPosition(StatsCanvas.ActualLeft() + x, StatsCanvas.ActualTop() + y, width, height, true);
    if (!card.bVisible) {
        card.Show();
    }
}

final function SelectCard(BTGUI_StatCard card)
{
    if (SelectedCard != none) {
        SelectedCard.bSelectedCard = false;
    }
    SelectedCard = card;
    card.bSelectedCard = true;
}

event Free()
{
    if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }

    SelectedCard = none;
    StatCards.Length = 0;
    StatsClient = none;
    super.Free();
}

function PostInitPanel()
{
    local int i;

    super.PostInitPanel();
    // Nine cards in each column, followed by the individual medal counts.
    if (StatCards.Length == 0) {
        StatCards.Length = 18 + ArrayCount(MedalTierLabels);
        for (i = 0; i < StatCards.Length; ++i) {
            StatCards[i] = BTGUI_StatCard(AddComponent(string(class'BTGUI_StatCard')));
            StatCards[i].OnSelectCard = SelectCard;
        }
    }
    StatsClient = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
}

private function RequestStats()
{
    StatsClient = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    if (StatsClient != none) {
        StatsClient.ServerRequestCompetitorStats();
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

        StatsLoadingSince = PlayerOwner().Level.TimeSeconds;
        RequestStats();
    } else if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
}

private function bool OpenMedalTarget(GUIComponent sender)
{
    PlayerOwner().ConsoleCommand("ShowMedalTarget");
    return true;
}

private function bool CopyPlayerLinkCode(GUIComponent sender)
{
    PlayerOwner().ConsoleCommand("mutate trialslinkcopy");
    return true;
}

private function bool UpdateDiscordButton(Canvas C)
{
    if (StatsClient == none || StatsClient.bDeleteMe) {
        StatsClient = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    }

    if (StatsClient == none || !StatsClient.bDiscordAvailable) {
        DiscordButton.Caption = "Discord unavailable";
    } else if (StatsClient.DiscordProfile.Username != "") {
        DiscordButton.Caption = "Discord linked";
    } else {
        DiscordButton.Caption = "Discord not linked";
    }
    return true;
}

private function bool OpenDiscordLink(GUIComponent sender)
{
    local BTGUI_DiscordLinkDialog dialog;

    if (!Controller.OpenMenu(string(class'BTGUI_DiscordLinkDialog'))) {
        return false;
    }
    dialog = BTGUI_DiscordLinkDialog(Controller.TopPage());
    if (dialog != none) {
        dialog.Setup(class'BTClient_ClientReplication'.static.GetRep(PlayerOwner()));
    }
    return true;
}

private function DrawSectionHeading(Canvas C, float X, float Y, float Width, string Caption)
{
    C.DrawColor = #0x9CCDE8FF;
    C.SetPos(X, Y);
    C.DrawTextClipped(Caption);

    C.DrawColor = #0x24658CFF;
    C.SetPos(X, Y + 18);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, 2, 0, 0, 1, 1);
}

private function DrawStatCard(Canvas C, float X, float Y, float Width, float Height, string Caption, string Value, optional Material Icon)
{
    local float valueRight, textWidth, textHeight, textY;

    PlaceCard(X, Y, Width, Height, Caption, Value);
    valueRight = class'BTStaticUtils'.static.DrawMetricCardBase(C, X, Y, Width, Height, Icon);

    C.TextSize(Value, textWidth, textHeight);
    textY = Y + (Height - textHeight)*0.5;
    C.DrawColor = class'BTStaticUtils'.default.StatCardLabelColor;
    C.SetPos(X + 10.0, textY);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, Caption,
        FMax(0.0, valueRight - textWidth - X - 20.0),, true));

    C.DrawColor = class'BTStaticUtils'.default.StatCardValueColor;
    C.SetPos(valueRight - textWidth, textY);
    C.DrawTextClipped(Value);
}

private function DrawMedalCounts(Canvas C, float X, float Y, float Width)
{
    local int i, tier;
    local float columnWidth, rowX, rowY, textWidth, textHeight;
    local string count;
    local Texture icon;

    columnWidth = (Width - 8)*0.5;
    for (i = 0; i < ArrayCount(MedalTierLabels); ++i) {
        tier = 5 - i;
        if (i == 6) {
            tier = 6;
        }
        rowX = X + (i % 2)*(columnWidth + 8);
        rowY = Y + (i / 2)*18;
        icon = class'BTClient_Resources'.default.MedalIcons[tier + 1];
        C.DrawColor = #0x19222CFF;
        C.SetPos(rowX, rowY);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', columnWidth, 16, 0, 0, 1, 1);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(rowX + 4, rowY + 2);
        C.DrawTileClipped(icon, 24, 12, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
        C.DrawColor = #0xB8C8D8FF;
        C.SetPos(rowX + 32, rowY + 2);
        C.DrawTextClipped(MedalTierLabels[tier]);
        count = class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.MedalsByTier[tier]);
        PlaceCard(rowX, rowY, columnWidth, 16, MedalTierLabels[tier] $ " medals", count);
        C.TextSize(count, textWidth, textHeight);
        C.DrawColor = #0xDCEBF5FF;
        C.SetPos(rowX + columnWidth - textWidth - 6, rowY + 2);
        C.DrawTextClipped(count);
    }
}

private function DrawServerRankBadge(Canvas C, float X, float Y, float Width, float Height, int Rank, int RankedPlayersCount)
{
    local float textWidth, textHeight;
    local int topPercent;
    local string rankText, percentText;

    C.DrawColor = #0x193C55FF;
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
    PlaceCard(X, Y, Width, Height, "Trial rank", rankText @ percentText);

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

    CardCount = 0;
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

    C.DrawColor = #0x514122F5;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 30, 0, 0, 1, 1);

    C.DrawColor = #0xE8B548C8;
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
    C.DrawColor = #0xFFD168FF;
    C.SetPos((width - textWidth) * 0.5, (30 - textHeight) * 0.5);
    C.DrawTextClipped("BESTTIMES CARD");
    C.DrawColor = #0xF2F6FCFF;
    C.SetPos(12, 38);
    C.DrawTextClipped(playerName);

    if (StatsClient == none || !StatsClient.CompetitorStats.bReady) {
        message = "Loading competitor statistics...";
        if (PlayerOwner().Level.TimeSeconds - StatsLoadingSince > 8.0) {
            message = "Waiting for the server to send competitor statistics.";
        }
        C.DrawColor = #0xC8D9E8FF;
        C.SetPos(12, 70);
        C.DrawTextClipped(message);
    } else {
        columnWidth = (width - 42) * 0.5;
        leftX = 12;
        rightX = leftX + columnWidth + 18;
        cardHeight = FMax(34, FMin(46, (height - 227) / 9));

        y = 62;
        DrawSectionHeading(C, leftX, y, columnWidth, "RANKED STANDING");
        y += 26;
        DrawServerRankBadge(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            StatsClient.CompetitorStats.OverallRank,
            StatsClient.CompetitorStats.RankedPlayersCount
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Competitor Rating", RatingText(StatsClient.CompetitorStats.Rating),
            Texture'DossierRatingIcon');
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Ranked Personal Bests", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.RankedRecords),
            Texture'PersonalRecordIcon');
        y += cardHeight + 5;
        DrawStatCard(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            "Record Stars (Top Times)",
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.NumberOneRecords),
            Texture'TopRecordIcon'
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Total Personal Bests", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.PersonalRecords),
            Texture'PersonalRecordIcon');
        y += cardHeight + 12;

        DrawSectionHeading(C, leftX, y, columnWidth, "TRIAL CAREER");
        y += 26;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Solo Completions", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.SoloFinishes),
            Texture'DossierSoloFinishIcon');
        y += cardHeight + 5;
        DrawStatCard(
            C,
            leftX,
            y,
            columnWidth,
            cardHeight,
            "Objectives Completed",
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Objectives),
            Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final'
        );
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Records Hijacked", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Hijacks),
            Texture'AchievementCategoryRecords');
        y += cardHeight + 5;
        DrawStatCard(C, leftX, y, columnWidth, cardHeight, "Map Sessions", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.RoundsPlayed),
            Texture'AchievementCategoryMapChallenges');

        y = 62;
        DrawSectionHeading(C, rightX, y, columnWidth, "PROGRESSION");
        y += 26;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Level", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Level),
            Texture'AchievementCategoryMastery');
        y += cardHeight + 5;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Total Experience", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Experience),
            Texture'DossierExperienceIcon');
        y += cardHeight + 5;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Liandri Credits", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Currency), class'BTClient_Resources'.default.CurrencyIcon);
        y += cardHeight + 5;
        value = StatsClient.CompetitorStats.PlayHours;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Hours Played", class'BTClient_Interaction'.static.Decimal(int(value)) $ " hours",
            Texture'DossierHoursIcon');
        y += cardHeight + 12;

        DrawSectionHeading(C, rightX, y, columnWidth, "ACCOLADES");
        y += 26;
        DrawStatCard(C, rightX, y, columnWidth, cardHeight, "Accolades Earned", class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Accolades),
            Texture'DossierAccoladesIcon');
        y += cardHeight + 5;
        DrawStatCard(
            C,
            rightX,
            y,
            columnWidth,
            cardHeight,
            "Accolade Points",
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.AccoladePoints),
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
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.Trophies),
            Texture'DossierTrophiesIcon'
        );
        y += cardHeight + 5;
        DrawStatCard(
            C,
            rightX,
            y,
            columnWidth,
            cardHeight,
            "Trophies Exchanged",
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.TrophiesExchanged),
            Texture'DossierTrophiesIcon'
        );
        y += cardHeight + 5;
        DrawStatCard(
            C,
            rightX,
            y,
            columnWidth,
            cardHeight,
            "Medals Earned",
            class'BTClient_Interaction'.static.Decimal(StatsClient.CompetitorStats.MedalsEarned),
            class'BTClient_Resources'.default.MedalsEarnedIcon
        );
        DrawMedalCounts(C, rightX, y + cardHeight + 5, columnWidth);
    }

    while (CardCount < StatCards.Length) {
        if (StatCards[CardCount].bVisible) {
            StatCards[CardCount].Hide();
        }
        ++CardCount;
    }

    if ((StatsClient == none || !StatsClient.CompetitorStats.bReady)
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
    MedalTierLabels(0)="Sapphire"
    MedalTierLabels(1)="Iron"
    MedalTierLabels(2)="Copper"
    MedalTierLabels(3)="Bronze"
    MedalTierLabels(4)="Silver"
    MedalTierLabels(5)="Gold"
    MedalTierLabels(6)="Architect"

    bAcceptsInput=true
    bTabStop=true

    Begin Object class=BTGUI_SectionPanel name=oPreviewCanvas
        WinWidth=0.300000
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="COMPETITOR"
    End Object
    PreviewCanvas=oPreviewCanvas

    Begin Object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinWidth=0.300000
        WinHeight=0.76
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
    End Object
    PawnPreview=oPawnPreview

    Begin Object Class=GUIButton Name=oPlayerLink
        Caption="Link player"
        StyleName="BTButton"
        WinLeft=0.025
        WinTop=0.70
        WinWidth=0.25
        WinHeight=0.06
        bBoundToParent=true
        bScaleToParent=true
        Hint="Copy a code to link this player in Account on the Trials site."
        OnClick=CopyPlayerLinkCode
    End Object
    PlayerLinkButton=oPlayerLink

    Begin Object Class=GUIButton Name=oDiscord
        Caption="Discord not linked"
        StyleName="BTSecondaryButton"
        WinLeft=0.025
        WinTop=0.78
        WinWidth=0.25
        WinHeight=0.06
        bBoundToParent=true
        bScaleToParent=true
        Hint="View your Discord link or connect your account."
        OnPreDraw=UpdateDiscordButton
        OnClick=OpenDiscordLink
    End Object
    DiscordButton=oDiscord

    Begin Object Class=GUIButton Name=oMedalTarget
        Caption="View Medal Challenges"
        StyleName="BTButton"
        WinLeft=0.025
        WinTop=0.855
        WinWidth=0.25
        WinHeight=0.06
        bBoundToParent=true
        bScaleToParent=true
        OnClick=OpenMedalTarget
    End Object
    MedalTargetButton=oMedalTarget

    Begin Object class=GUIImage name=oStatsCanvas
        WinWidth=0.690000
        WinHeight=0.94
        WinLeft=0.310000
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
