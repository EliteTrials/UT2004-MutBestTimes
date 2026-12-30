// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_TrialScoreboardView extends GUIComponent
    dependson(BTPlayerRepresentation);

struct ScoreboardBounds
{
    var float X, Y, W, H;
};

var private BTClient_TrialScoreBoard Source;
var private BTClient_Config BTConfig;
var private ScoreboardBounds PlayerPanel, SpectatorPanel, PlayerRows, SpectatorRows, CloseControl;
var private int FirstPlayer, FirstSpectator, VisiblePlayers, VisibleSpectators;
var private int DrawnFirstPlayer, DrawnFirstSpectator;
var private int HoveredPlayerRow, HoveredSpectatorRow;
var private float Scale, Inset, VerticalInset, LineHeight;
var private float PlayerRowHoverStartedAt, SpectatorRowHoverStartedAt;
var private Font SecondaryHeaderFont;
var private float SecondaryHeaderHeight;
var private bool bShowNet, bShowHover, bShowCheckpointLives;
var private float PointerX, PointerY;
var private string HoverIconHint;
var private BTPlayerRepresentationProviderContract PlayerRepresentationProvider;
var private LevelInfo PlayerRepresentationLevel;
var private bool bPlayerRepresentationProviderChecked, bPlayerRepresentationProviderWasFound;
var private const Color PanelColor, HeaderColor, PlayerColumnHeaderColor, RowColor, OddRowColor, LocalRowColor,
    HoverRowColor, LabelColor, DetailColor;

final function ClearSource()
{
    Source = none;
    BTConfig = none;
    PlayerRepresentationProvider = none;
    PlayerRepresentationLevel = none;
    bPlayerRepresentationProviderChecked = false;
    bPlayerRepresentationProviderWasFound = false;
}

final function Initialize(BTClient_TrialScoreBoard scoreboard)
{
    Source = scoreboard;
    BTConfig = class'BTClient_Config'.static.FindSavedData();
}

final function ResetScroll()
{
    FirstPlayer = 0;
    FirstSpectator = 0;
    HoveredPlayerRow = -1;
    HoveredSpectatorRow = -1;
    HoverIconHint = "";
}

final function bool HandleScroll(float mouseX, float mouseY, int step, optional bool bPage)
{
    if (Source == none) {
        return false;
    }
    if (Source.bDeleteMe) {
        Source = none;
        return false;
    }

    if (!bPage && Contains(SpectatorPanel, mouseX, mouseY)) {
        FirstSpectator = Clamp(FirstSpectator + step, 0, Max(0, Source.SortedSpectators.Length - VisibleSpectators));
        return true;
    }
    if (bPage || Contains(PlayerPanel, mouseX, mouseY)) {
        if (bPage) {
            step *= Max(1, VisiblePlayers - 1);
        }
        FirstPlayer = Clamp(FirstPlayer + step, 0, Max(0, Source.SortedPlayers.Length - VisiblePlayers));
        return true;
    }
    return false;
}

final function bool IsCloseControl(float mouseX, float mouseY)
{
    return Contains(CloseControl, mouseX, mouseY);
}

final function PlayerReplicationInfo GetPlayerAt(float mouseX, float mouseY)
{
    local int row;

    if (Source == none) {
        return none;
    }
    if (Source.bDeleteMe) {
        Source = none;
        return none;
    }

    if (Contains(PlayerRows, mouseX, mouseY)) {
        row = DrawnFirstPlayer + int((mouseY - PlayerRows.Y)/(2*LineHeight + 2*VerticalInset));
        if (row < Source.SortedPlayers.Length) {
            return Source.SortedPlayers[row];
        }
    }
    if (Contains(SpectatorRows, mouseX, mouseY)) {
        row = DrawnFirstSpectator + int((mouseY - SpectatorRows.Y)/(LineHeight + 2*VerticalInset));
        if (row < Source.SortedSpectators.Length) {
            return Source.SortedSpectators[row];
        }
    }

    return none;
}

private final function bool Contains(ScoreboardBounds panel, float x, float y)
{
    return x >= panel.X && x < panel.X + panel.W && y >= panel.Y && y < panel.Y + panel.H;
}

final function DrawTrialScoreboard(
    Canvas C,
    optional bool bInteractive,
    optional bool bHoverEnabled,
    optional float mouseX,
    optional float mouseY)
{
    local PlayerController player;
    local BTClient_ClientReplication client;
    local BTCheckpointReplicationInfo checkpointInfo;
    local Font oldFont, mainFont;
    local Color oldColor;
    local byte oldStyle;
    local float margin, gap, rightX, rightWidth, mapHeight, maxHeight, unused, currentTime;

    if (Source == none) {
        return;
    }
    if (Source.bDeleteMe) {
        Source = none;
        return;
    }

    bShowHover = bInteractive && bHoverEnabled;
    PointerX = mouseX;
    PointerY = mouseY;
    HoverIconHint = "";
    HoverIconHint = "";
    player = PlayerController(Source.Owner);
    client = class'BTClient_ClientReplication'.static.GetCRI(player.PlayerReplicationInfo);
    if (client != none) {
        checkpointInfo = client.CPRI;
    }
    bShowCheckpointLives = checkpointInfo != none && checkpointInfo.CheckpointLivesRemaining >= 0;
    Scale = BTConfig.GetHUDScale(player, BTConfig.ScoreboardHUDScale);
    currentTime = player.Level.TimeSeconds;
    // Keep the side-by-side layout legible at small resolutions or high HUD scales.
    Scale = FMin(Scale, FMin(C.ClipX/520.0, C.ClipY/300.0));
    Inset = FMax(6.0, 12.0*Scale);
    VerticalInset = FMax(3.0, 5.0*Scale);
    margin = FMax(10.0, C.ClipX*0.022);
    gap = FMax(8.0, 12.0*Scale);
    maxHeight = C.ClipY - 2*margin;
    bShowNet = player.Level.NetMode != NM_Standalone;

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    mainFont = class'BTClient_Interaction'.static.GetScreenFont(C, Scale);
    SecondaryHeaderFont = class'BTClient_Resources'.static.GetHUDTextFont(
        class'BTClient_Interaction'.static.GetFontSize(C), Scale, 1
    );
    C.Font = SecondaryHeaderFont;
    C.TextSize("Ag", unused, SecondaryHeaderHeight);
    C.Font = mainFont;
    C.Style = player.ERenderStyle.STY_Alpha;
    C.TextSize("Ag", unused, LineHeight);

    PlayerPanel.X = margin;
    PlayerPanel.Y = margin;
    PlayerPanel.W = (C.ClipX - 2*margin - gap)*0.63;
    rightX = PlayerPanel.X + PlayerPanel.W + gap;
    rightWidth = C.ClipX - margin - rightX;
    DrawPlayers(C, player.PlayerReplicationInfo, maxHeight, bInteractive, currentTime);

    mapHeight = class'BTGUI_TrialScoreboardMap'.static.DrawMapCard(
        C,
        player,
        rightX,
        margin,
        rightWidth,
        FMin(maxHeight*0.44, maxHeight - 4*LineHeight - 6*VerticalInset),
        Scale,
        Inset,
        VerticalInset
    );
    SpectatorPanel.X = rightX;
    SpectatorPanel.Y = margin + mapHeight;
    if (mapHeight > 0) {
        SpectatorPanel.Y += gap;
    }
    SpectatorPanel.W = rightWidth;
    DrawSpectators(C, player.PlayerReplicationInfo, C.ClipY - margin - SpectatorPanel.Y, currentTime);
    if (HoverIconHint != "") {
        DrawIconTooltip(C);
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
}

private final function DrawPlayers(
    Canvas C,
    PlayerReplicationInfo localPlayer,
    float maxHeight,
    bool bInteractive,
    float currentTime)
{
    local PlayerReplicationInfo player;
    local float x, y, w, heading, headers, rowHeight, footerHeight, usableHeight, hoverAge;
    local float scoreX, deathsX, livesX, timeX, pingX, compactInset, timeWidth;
    local int i, total, hoveredRowIndex;

    x = PlayerPanel.X;
    y = PlayerPanel.Y;
    w = PlayerPanel.W;
    heading = LineHeight + 2*VerticalInset;
    headers = 2*LineHeight + 2*VerticalInset;
    rowHeight = 2*LineHeight + 2*VerticalInset;
    total = Source.SortedPlayers.Length;
    usableHeight = maxHeight - heading - headers;
    if (total*rowHeight > usableHeight) {
        footerHeight = heading;
        usableHeight -= footerHeight;
    }
    VisiblePlayers = Min(total, Max(1, int(usableHeight/rowHeight)));
    FirstPlayer = Clamp(FirstPlayer, 0, total - VisiblePlayers);
    PlayerPanel.H = heading + headers + Max(1, VisiblePlayers)*rowHeight + footerHeight;

    DrawTitle(C, x, y, w, "PLAYERS" @ total);
    CloseControl.W = 0;
    if (bInteractive) {
        CloseControl.X = x + w - heading;
        CloseControl.Y = y;
        CloseControl.W = heading;
        CloseControl.H = heading;
        DrawBlock(C, CloseControl.X, y, heading, heading, LocalRowColor);
        DrawRight(C, x + w - Inset, y + VerticalInset, "X", LabelColor);
    }

    // Keep the numeric columns readable when the large panel gutters wouldn't fit.
    compactInset = FMin(Inset, FMax(4.0, w*0.015));
    pingX = x + w;
    timeWidth = w*0.31;
    if (bShowNet) {
        pingX -= GetColumnWidth(C, "999 ms", w*0.12, compactInset);
        timeWidth = w*0.19;
    }
    timeX = pingX - GetColumnWidth(C, "Pers. Best", timeWidth, compactInset);
    livesX = timeX;
    if (bShowCheckpointLives) {
        livesX = timeX - GetColumnWidth(C, "Lives", w*0.10, compactInset);
    }
    deathsX = livesX - GetColumnWidth(C, "Deaths", w*0.11, compactInset);
    scoreX = deathsX - GetColumnWidth(C, "Objectives", w*0.13, compactInset);
    y += heading;
    DrawColumn(C, x, y, scoreX - x, Inset, "Name", "Location / Title");
    DrawColumn(C, scoreX, y, deathsX - scoreX, compactInset, "Score", "Objectives");
    DrawColumn(C, deathsX, y, livesX - deathsX, compactInset, "Deaths");
    if (bShowCheckpointLives) {
        DrawColumn(C, livesX, y, timeX - livesX, compactInset, "Lives", "Checkpoint", "CP", true);
    }
    DrawColumn(C, timeX, y, pingX - timeX, compactInset, "Time", "Personal Best", "Pers. Best");
    if (bShowNet) {
        DrawColumn(C, pingX, y, x + w - pingX, compactInset, "Ping", "P/L", "", true);
    }
    y += headers;
    PlayerRows = PlayerPanel;
    PlayerRows.Y = y;
    PlayerRows.H = VisiblePlayers*rowHeight;
    DrawnFirstPlayer = FirstPlayer;
    hoveredRowIndex = -1;
    if (bShowHover && Contains(PlayerRows, PointerX, PointerY)) {
        hoveredRowIndex = DrawnFirstPlayer + int((PointerY - PlayerRows.Y)/rowHeight);
    }
    if (hoveredRowIndex != HoveredPlayerRow) {
        HoveredPlayerRow = hoveredRowIndex;
        PlayerRowHoverStartedAt = currentTime;
    }
    hoverAge = currentTime - PlayerRowHoverStartedAt;

    if (total == 0) {
        DrawBlock(C, x, y, w, rowHeight, PanelColor);
        DrawLabel(C, x + Inset, y + VerticalInset, w - 2*Inset, "No active players", DetailColor);
    }
    for (i = FirstPlayer; i < FirstPlayer + VisiblePlayers; ++i) {
        player = Source.SortedPlayers[i];
        if (player != none) {
            DrawPlayer(C, player, localPlayer, i, y, rowHeight, scoreX, deathsX, livesX, timeX, pingX, compactInset,
                i == HoveredPlayerRow, hoverAge);
        }
        y += rowHeight;
    }

    if (footerHeight > 0) {
        DrawRange(C, x, y, w, FirstPlayer, VisiblePlayers, total);
    }
}

private final function DrawPlayer(
    Canvas C,
    PlayerReplicationInfo player,
    PlayerReplicationInfo localPlayer,
    int index,
    float y,
    float rowHeight,
    float scoreX,
    float deathsX,
    float livesX,
    float timeX,
    float pingX,
    float compactInset,
    bool bHovered,
    float hoverAge)
{
    local BTClient_ClientReplication CRI;
    local BTCheckpointReplicationInfo checkpointInfo;
    local ASPlayerReplicationInfo assaultPlayer;
    local Color subtitleColor;
    local string subtitle, badges, personalTime, groupName, personalTitle, subtitleTail;
    local float x, top, nameX, nameWidth, subtitleWidth, subtitleMaxWidth, titleDrawnWidth;
    local float timeWidth, timeXl, timeYl, badgeWidth, unused, titleTime;
    local float medalX, medalWidth, medalHeight;
    local int objectives;
    local BTClient_ClientReplication.ETitleEffectType titleEffectType;

    x = PlayerPanel.X;
    top = y + VerticalInset;
    DrawRow(C, x, y, PlayerPanel.W, rowHeight, index, player == localPlayer,
        player.bOutOfLives, bHovered, hoverAge);

    CRI = class'BTClient_ClientReplication'.static.GetCRI(player);
    if (CRI != none) {
        checkpointInfo = CRI.CPRI;
    }
    nameX = DrawPlayerName(C, player, CRI, x + Inset, top, scoreX - x - 2*Inset);
    nameWidth = scoreX - nameX - Inset;
    if (CRI != none && CRI.DiscordProfile.Username != ""
        && CRI.DiscordProfile.DisplayName != "") {
        SetIconTooltip("Discord: " $ CRI.DiscordProfile.DisplayName,
            nameX, top, nameWidth, 2*LineHeight);
    }
    if (player.bReadyToPlay && !player.bIsSpectator) {
        badges = badges @ ("[" $ class'ScoreBoardDeathMatch'.default.ReadyText $ "]");
    }

    subtitleColor = DetailColor;
    subtitle = player.GetLocationName();
    if (CRI != none && CRI.Title != "") {
        personalTitle = CRI.Title;
        subtitleColor = CRI.PersonalTitleEffectColor;
        titleEffectType = CRI.PersonalTitleEffectType;
    }
    groupName = GetPlayerGroupName(player);
    if (personalTitle != "" && groupName != "") {
        subtitleTail = " | " $ groupName;
    } else if (groupName != "") {
        if (subtitle != "") {
            subtitle $= " | ";
        }
        subtitle $= groupName;
    }
    if (CRI != none && CRI.DiscordProfile.Username != "") {
        if (personalTitle != "") {
            subtitleTail $= " | @" $ CRI.DiscordProfile.Username;
        } else {
            if (subtitle != "") {
                subtitle $= " | ";
            }
            subtitle $= "@" $ CRI.DiscordProfile.Username;
        }
    }
    if (Left(badges, 1) == " ") {
        badges = Mid(badges, 1);
    }
    if (badges != "") {
        C.StrLen(class'GameInfo'.static.StripColor(badges), badgeWidth, unused);
        badgeWidth = FMin(badgeWidth + 1, nameWidth*0.5);
    }
    subtitleMaxWidth = nameWidth;
    if (badgeWidth > 0) {
        subtitleMaxWidth = FMax(0.0, nameWidth - badgeWidth - Inset);
    }
    if (personalTitle != "") {
        if (CRI.Level != none) {
            titleTime = CRI.Level.TimeSeconds;
        }
        subtitleWidth = DrawPersonalTitle(
            C, nameX, top + LineHeight, subtitleMaxWidth, personalTitle,
            subtitleColor, titleEffectType, titleTime);
        if (subtitleTail != "" && subtitleWidth < subtitleMaxWidth) {
            subtitleTail = class'BTStaticUtils'.static.FitMessageText(
                C, subtitleTail, subtitleMaxWidth - subtitleWidth);
            DrawLabel(C, nameX + subtitleWidth, top + LineHeight,
                subtitleMaxWidth - subtitleWidth, subtitleTail, DetailColor);
            C.StrLen(subtitleTail, titleDrawnWidth, unused);
            subtitleWidth += titleDrawnWidth;
        }
    } else {
        subtitle = class'BTStaticUtils'.static.FitMessageText(C, subtitle, subtitleMaxWidth);
        C.StrLen(class'GameInfo'.static.StripColor(subtitle), subtitleWidth, unused);
        DrawLabel(C, nameX, top + LineHeight, subtitleMaxWidth, subtitle, DetailColor);
    }
    if (badgeWidth > 0) {
        if (subtitle != "" || personalTitle != "") {
            subtitleWidth += Inset;
        }
        DrawLabel(C, nameX + subtitleWidth, top + LineHeight, badgeWidth, badges, DetailColor);
    }

    DrawLabel(C, scoreX + compactInset, top, deathsX - scoreX - 2*compactInset, string(Min(int(player.Score), 9999)), LabelColor);
    assaultPlayer = ASPlayerReplicationInfo(player);
    if (assaultPlayer != none) {
        objectives = assaultPlayer.DisabledObjectivesCount + assaultPlayer.DisabledFinalObjective;
        if (objectives > 0) {
            DrawObjectiveCount(C, scoreX + compactInset, top + LineHeight, objectives);
        }
    }
    DrawLabel(C, deathsX + compactInset, top, livesX - deathsX - 2*compactInset, string(int(player.Deaths)), LabelColor);
    if (bShowCheckpointLives) {
        DrawCheckpointLives(C, checkpointInfo, livesX, timeX, top, compactInset);
    }

    timeWidth = pingX - timeX - 2*compactInset;
    DrawLabel(C, timeX + compactInset, top, timeWidth,
        class'BTClient_Interaction'.static.StrlNoMS(Max(0, Source.SavedElapsedTime - player.StartTime)), LabelColor);
    if (CRI != none && CRI.PersonalTime > 0) {
        personalTime = class'BTClient_Interaction'.static.FormatTime(CRI.PersonalTime);
        class'BTClient_Interaction'.static.RecordTimeTextSize(C, personalTime, timeXl, timeYl,,, Scale);
        if (timeXl <= timeWidth && timeYl <= LineHeight + compactInset) {
            class'BTClient_Interaction'.static.DrawRecordTimeText(
                C, timeX + compactInset, top + LineHeight, personalTime,
                class'BTStaticUtils'.default.PersonalBestColor, 0.0, 0.0, false, false, Scale
            );
        } else {
            DrawLabel(C, timeX + compactInset, top + LineHeight, timeWidth, personalTime, class'BTStaticUtils'.default.PersonalBestColor);
            C.StrLen(personalTime, timeXl, timeYl);
        }
        if (CRI.PersonalMedalMask != 0) {
            medalHeight = LineHeight;
            medalX = timeX + compactInset + timeXl + compactInset;
            medalWidth = FMin(pingX - compactInset - medalX,
                class'BTStaticUtils'.static.GetCompactMedalWidth(CRI.PersonalMedalMask, medalHeight));
            if (medalWidth >= medalHeight) {
                SetIconTooltip(class'BTStaticUtils'.static.GetRecordMedalHint(CRI.PersonalMedalMask, true),
                    medalX, top + LineHeight, medalWidth, medalHeight);
                class'BTStaticUtils'.static.DrawRecordMedals(C, CRI.PersonalMedalMask, medalX,
                    top + LineHeight, medalWidth, medalHeight, class'HUD'.default.WhiteColor, 0, true);
            }
        }
    }

    if (bShowNet && !player.bBot) {
        DrawRight(C, x + PlayerPanel.W - compactInset, top, string(Min(999, 4*player.Ping)) @ "ms", LabelColor);
        if (player.PacketLoss > 0) {
            DrawRight(C, x + PlayerPanel.W - compactInset, top + LineHeight, string(player.PacketLoss), DetailColor);
        }
    }
}

private final function DrawCheckpointLives(
    Canvas C,
    BTCheckpointReplicationInfo checkpointInfo,
    float x,
    float right,
    float y,
    float padding)
{
    local float columnWidth, iconSize, iconX, iconY, countWidth, countHeight, gap, totalWidth;
    local string countText, checkpointHint;
    local Color checkpointColor, iconColor, countColor;

    columnWidth = right - x - 2*padding;
    if (checkpointInfo == none || checkpointInfo.CheckpointLivesRemaining < 0) {
        DrawRight(C, right - padding, y, "-", DetailColor);
        return;
    }

    countText = string(checkpointInfo.CheckpointLivesRemaining);
    checkpointColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    iconColor = class'HUD'.default.WhiteColor;
    countColor = LabelColor;
    if (checkpointInfo.bCheckpointHasLocation && checkpointInfo.bCheckpointWillRespawn) {
        iconColor = checkpointColor;
        countColor = checkpointColor;
        checkpointHint = "Checkpoint active: " $ countText
            @ Eval(checkpointInfo.CheckpointLivesRemaining == 1, "life", "lives");
    } else {
        checkpointHint = countText
            @ Eval(checkpointInfo.CheckpointLivesRemaining == 1, "life", "lives") $ " remaining";
    }

    C.TextSize(countText, countWidth, countHeight);
    iconSize = LineHeight;
    gap = FMax(2.0, 3.0*Scale);
    totalWidth = iconSize + gap + countWidth;
    iconX = x + FMax(0.0, (columnWidth - totalWidth)*0.5);
    iconY = y + (LineHeight - iconSize)*0.5;

    C.DrawColor = iconColor;
    C.SetPos(iconX, iconY);
    C.DrawTile(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);
    SetIconTooltip(checkpointHint, iconX, iconY, iconSize, iconSize);
    DrawLabel(C, iconX + iconSize + gap, y, columnWidth - (iconX - x) - iconSize - gap,
        countText, countColor);
}

private final function DrawObjectiveCount(Canvas C, float x, float y, int count)
{
    local float iconSize, textWidth, textHeight;
    local string label;

    label = string(count);
    C.StrLen(label, textWidth, textHeight);
    iconSize = LineHeight + VerticalInset;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(x, y + (LineHeight - iconSize)*0.5);
    C.DrawTile(Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final', iconSize, iconSize, 0, 0, 128, 128);
    SetIconTooltip("Objectives completed: " $ label, x, y + (LineHeight - iconSize)*0.5, iconSize, iconSize);

    C.DrawColor = class'HUD'.default.GoldColor;
    C.SetPos(x + (iconSize - textWidth)*0.5, y + (LineHeight - textHeight)*0.5);
    C.DrawTextClipped(label);
}

private final function string GetPlayerGroupName(PlayerReplicationInfo player)
{
    local LinkedReplicationInfo linkedInfo;
    local ReplicationInfo group;
    local int groupId;

    for (linkedInfo = player.CustomReplicationInfo; linkedInfo != none; linkedInfo = linkedInfo.NextReplicationInfo) {
        if (linkedInfo.IsA('GroupPlayerLinkedReplicationInfo')) {
            groupId = int(linkedInfo.GetPropertyText("PlayerGroupId"));
            if (groupId >= 0) {
                foreach Source.DynamicActors(class'ReplicationInfo', group) {
                    if (group.IsA('GroupInstance') && int(group.GetPropertyText("GroupId")) == groupId) {
                        return group.GetPropertyText("GroupName");
                    }
                }
            }
            break;
        }
    }

    return "";
}

private final function DrawSpectators(
    Canvas C,
    PlayerReplicationInfo localPlayer,
    float maxHeight,
    float currentTime)
{
    local PlayerReplicationInfo player;
    local BTClient_ClientReplication CRI;
    local float x, y, w, heading, rowHeight, footerHeight, nameWidth, usableHeight, hoverAge;
    local int i, total, hoveredRowIndex;

    x = SpectatorPanel.X;
    y = SpectatorPanel.Y;
    w = SpectatorPanel.W;
    heading = LineHeight + 2*VerticalInset;
    rowHeight = LineHeight + 2*VerticalInset;
    usableHeight = maxHeight - heading;
    total = Source.SortedSpectators.Length;
    if (total*rowHeight > usableHeight) {
        footerHeight = heading;
        usableHeight -= footerHeight;
    }

    VisibleSpectators = Min(total, Max(1, int(usableHeight/rowHeight)));
    FirstSpectator = Clamp(FirstSpectator, 0, total - VisibleSpectators);
    SpectatorPanel.H = heading + Max(1, VisibleSpectators)*rowHeight + footerHeight;
    DrawTitle(C, x, y, w, "SPECTATORS" @ total);
    y += heading;
    SpectatorRows = SpectatorPanel;
    SpectatorRows.Y = y;
    SpectatorRows.H = VisibleSpectators*rowHeight;
    DrawnFirstSpectator = FirstSpectator;
    hoveredRowIndex = -1;
    if (bShowHover && Contains(SpectatorRows, PointerX, PointerY)) {
        hoveredRowIndex = DrawnFirstSpectator + int((PointerY - SpectatorRows.Y)/rowHeight);
    }
    if (hoveredRowIndex != HoveredSpectatorRow) {
        HoveredSpectatorRow = hoveredRowIndex;
        SpectatorRowHoverStartedAt = currentTime;
    }
    hoverAge = currentTime - SpectatorRowHoverStartedAt;
    if (total == 0) {
        DrawBlock(C, x, y, w, rowHeight, PanelColor);
        DrawLabel(C, x + Inset, y + VerticalInset, w - 2*Inset, "No spectators", DetailColor);
        return;
    }

    nameWidth = w - 2*Inset;
    if (bShowNet) {
        nameWidth -= LineHeight*3;
    }
    for (i = FirstSpectator; i < FirstSpectator + VisibleSpectators; ++i) {
        player = Source.SortedSpectators[i];
        if (player != none) {
            DrawRow(C, x, y, w, rowHeight, i, player == localPlayer, false,
                i == HoveredSpectatorRow, hoverAge);
            CRI = class'BTClient_ClientReplication'.static.GetCRI(player);
            DrawPlayerName(C, player, CRI, x + Inset, y + VerticalInset, nameWidth);
            if (bShowNet) {
                DrawRight(C, x + w - Inset, y + VerticalInset, string(Min(999, 4*player.Ping)) @ "ms", DetailColor);
            }
        }
        y += rowHeight;
    }
    if (footerHeight > 0) {
        DrawRange(C, x, y, w, FirstSpectator, VisibleSpectators, total);
    }
}

private final function float DrawPlayerName(
    Canvas C,
    PlayerReplicationInfo player,
    BTClient_ClientReplication CRI,
    float x,
    float y,
    float width)
{
    local float flagWidth, flagHeight, flagGap, premiumWidth;
    local float renderedWidth, renderedHeight;
    local LevelInfo currentLevel;
    local string coloredName;
    local Color starColor;

    if (player.bAdmin || (CRI != none && CRI.bIsPremiumMember)) {
        C.TextSize("*", premiumWidth, flagHeight);
        SetIconTooltip(Eval(player.bAdmin, "Administrator", "Premium member"), x, y, premiumWidth + 1.0, LineHeight);
        starColor = class'BTClient_PremLocalMessage'.default.DrawColor;
        if (player.bAdmin) {
            starColor = class'HUD'.default.RedColor;
        }
        DrawLabel(C, x, y, premiumWidth + 1.0, "*", starColor);
        flagGap = FMax(2.0, 3.0*Scale);
        x += premiumWidth + flagGap;
        width -= premiumWidth + flagGap;
    }
    if (CRI != none && CRI.CountryCode != "") {
        if (CRI.CountryFlag == none) {
            CRI.CountryFlag = class'BTClient_CountryFlags'.static.LoadCountryFlag(CRI.CountryCode);
        }
        if (CRI.CountryFlag != none) {
            class'BTClient_CountryFlags'.static.GetCountryFlagSize(LineHeight, flagWidth, flagHeight);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.SetPos(x, y + (LineHeight - flagHeight)*0.5);
            C.DrawTile(CRI.CountryFlag, flagWidth, flagHeight, 0, 0, 128, 96);
            SetIconTooltip("Country: " $ CRI.CountryCode, x, y + (LineHeight - flagHeight)*0.5,
                flagWidth, flagHeight);
            flagGap = FMax(4.0, 7.0*Scale);
            x += flagWidth + flagGap;
            width -= flagWidth + flagGap;
        }
    }
    if (C.Viewport != none && C.Viewport.Actor != none) {
        currentLevel = C.Viewport.Actor.Level;
    }
    if (currentLevel != PlayerRepresentationLevel) {
        PlayerRepresentationLevel = currentLevel;
        PlayerRepresentationProvider = none;
        bPlayerRepresentationProviderChecked = false;
        bPlayerRepresentationProviderWasFound = false;
    } else if (bPlayerRepresentationProviderWasFound && PlayerRepresentationProvider == none) {
        bPlayerRepresentationProviderChecked = false;
    }
    if (!bPlayerRepresentationProviderChecked) {
        PlayerRepresentationProvider = class'BTPlayerRepresentation'.static.FindProvider(C, player);
        bPlayerRepresentationProviderChecked = true;
        bPlayerRepresentationProviderWasFound = PlayerRepresentationProvider != none;
    }
    coloredName = class'UTComp_PRIMock'.static.GetColoredName(player);
    class'BTPlayerRepresentation'.static.RenderPlayerPresentation(
        C, player, coloredName, C.Font, LabelColor, 1.0, x, y, width, LineHeight,
        'Scoreboard', renderedWidth, renderedHeight, PlayerRepresentationProvider, true);
    return x;
}

private final function float DrawPersonalTitle(
    Canvas C,
    float x,
    float y,
    float width,
    string title,
    Color effectColor,
    BTClient_ClientReplication.ETitleEffectType effectType,
    float time)
{
    local float titleWidth, titleHeight, scrollGap, cycle, offset;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;

    if (title == "" || width <= 0.0) {
        return 0.0;
    }

    effectColor = class'BTStaticUtils'.static.ApplyTitleEffectColor(effectColor, effectType, time);
    C.TextSize(title, titleWidth, titleHeight);
    if (effectType == TET_Scroll && titleWidth > width) {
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

        C.SetOrigin(int(x), int(y));
        C.SetClip(width, LineHeight);
        C.Style = 1;
        C.bCenter = false;
        C.DrawColor = effectColor;
        scrollGap = FMax(16.0, LineHeight);
        cycle = titleWidth + scrollGap;
        offset = time*28.0 - float(int(time*28.0/cycle))*cycle;
        C.SetPos(-offset, 0.0);
        C.DrawTextClipped(title, false);
        C.SetPos(titleWidth + scrollGap - offset, 0.0);
        C.DrawTextClipped(title, false);

        C.SetOrigin(oldOrgX, oldOrgY);
        C.SetClip(oldClipX, oldClipY);
        C.Style = oldStyle;
        C.DrawColor = oldDrawColor;
        C.Font = oldFont;
        C.bCenter = oldCenter;
        C.SetPos(oldCurX, oldCurY);
        return width;
    }

    title = class'BTStaticUtils'.static.FitMessageText(C, title, width);
    C.TextSize(title, titleWidth, titleHeight);
    DrawLabel(C, x, y, width, title, effectColor);
    return FMin(titleWidth, width);
}

private final function float GetColumnWidth(Canvas C, string label, float minWidth, float padding)
{
    local float labelWidth, unused;

    C.StrLen(label, labelWidth, unused);
    return FMax(minWidth, labelWidth + 2*padding + 1);
}

private final function DrawColumn(
    Canvas C,
    float x,
    float y,
    float w,
    float padding,
    string title,
    optional string subtitle,
    optional string shortSubtitle,
    optional bool bRightAlign)
{
    local float maxWidth, textWidth, unused;
    local Font oldFont;

    DrawBlock(C, x, y, w, 2*LineHeight + 2*VerticalInset, PanelColor);
    DrawBlock(C, x, y, w - 2, LineHeight + VerticalInset, PlayerColumnHeaderColor);
    maxWidth = w - 2*padding;
    if (bRightAlign) {
        DrawRight(C, x + w - padding, y + VerticalInset*0.5, title, LabelColor);
    } else {
        DrawLabel(C, x + padding, y + VerticalInset*0.5, maxWidth, title, LabelColor);
    }
    oldFont = C.Font;
    C.Font = SecondaryHeaderFont;
    if (shortSubtitle != "") {
        C.TextSize(subtitle, textWidth, unused);
        if (textWidth > maxWidth) {
            subtitle = shortSubtitle;
        }
    }
    if (bRightAlign) {
        DrawRight(
            C,
            x + w - padding,
            y + LineHeight + VerticalInset + (LineHeight - SecondaryHeaderHeight)*0.5,
            subtitle,
            DetailColor);
    } else {
        DrawLabel(C, x + padding, y + LineHeight + VerticalInset + (LineHeight - SecondaryHeaderHeight)*0.5, maxWidth, subtitle, DetailColor);
    }
    C.Font = oldFont;
}

private final function DrawRow(
    Canvas C,
    float x,
    float y,
    float w,
    float h,
    int index,
    bool bLocal,
    bool bOut,
    bool bHovered,
    float hoverAge)
{
    local Color fill, hoverFill;
    local float bracketStretch;

    if (bLocal) {
        fill = LocalRowColor;
    } else if ((index & 1) != 0) {
        fill = OddRowColor;
    } else {
        fill = RowColor;
    }
    if (bOut) {
        fill.A /= 2;
    }
    DrawBlock(C, x, y, w, h - 1, fill);
    if (bHovered) {
        hoverFill = HoverRowColor;
        hoverFill.A = byte(float(hoverFill.A)*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge));
        DrawBlock(C, x, y, w, h - 1, hoverFill);
    }
    if (bLocal || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, x, y, w, h - 1, bracketStretch);
    }
}

private final function SetIconTooltip(string hint, float x, float y, float width, float height)
{
    if (bShowHover && hint != "" && PointerX >= x && PointerX < x + width
        && PointerY >= y && PointerY < y + height) {
        HoverIconHint = hint;
    }
}

private final function WrapTooltip(Canvas C, string text, float maxWidth, out array<string> lines)
{
    local int i, lastSpace, splitAt;
    local float width, height;

    lines.Length = 0;
    while (text != "") {
        C.TextSize(text, width, height);
        if (width <= maxWidth) {
            lines[lines.Length] = text;
            return;
        }
        lastSpace = -1;
        for (i = 1; i <= Len(text); ++i) {
            if (Mid(text, i - 1, 1) == " ") {
                lastSpace = i - 1;
            }
            C.TextSize(Left(text, i), width, height);
            if (width > maxWidth) {
                break;
            }
        }
        splitAt = Max(1, i - 1);
        if (lastSpace > 0) {
            splitAt = lastSpace;
        }
        lines[lines.Length] = Left(text, splitAt);
        text = Mid(text, splitAt);
        while (Left(text, 1) == " ") {
            text = Mid(text, 1);
        }
    }
}

private final function DrawIconTooltip(Canvas C)
{
    local float x, y, width, height, textWidth, textHeight, lineWidth, maxWidth;
    local float oldCurX, oldCurY, oldCurYL;
    local array<string> lines;
    local int i;
    local byte oldStyle;
    local Color oldColor;
    local Font oldFont;
    local bool oldCenter;

    if (!bShowHover || HoverIconHint == "") {
        return;
    }

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    oldCenter = C.bCenter;
    C.Font = SecondaryHeaderFont;
    C.bCenter = false;
    maxWidth = FMax(1.0, FMin(480.0*Scale, C.ClipX - 32.0));
    WrapTooltip(C, HoverIconHint, maxWidth, lines);
    C.TextSize("Ag", textWidth, textHeight);
    textWidth = 0.0;
    for (i = 0; i < lines.Length; ++i) {
        C.TextSize(lines[i], lineWidth, height);
        textWidth = FMax(textWidth, lineWidth);
        textHeight = FMax(textHeight, height);
    }
    width = textWidth + 16.0;
    height = textHeight*lines.Length + 12.0;
    x = PointerX + 12.0;
    if (x + width > C.ClipX - 8.0) {
        x = PointerX - width - 12.0;
    }
    x = FClamp(x, 8.0, FMax(8.0, C.ClipX - width - 8.0));
    y = PointerY + 12.0;
    if (y + height > C.ClipY - 8.0) {
        y = PointerY - height - 12.0;
    }
    y = FClamp(y, 8.0, FMax(8.0, C.ClipY - height - 8.0));

    C.Style = 1;
    C.DrawColor = class'Canvas'.static.MakeColor(6, 24, 43, 245);
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = class'Canvas'.static.MakeColor(40, 137, 185, 230);
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', width, 1.0, 0, 0, 1, 1);
    C.SetPos(x, y + height - 1.0);
    C.DrawTile(Texture'Engine.WhiteTexture', width, 1.0, 0, 0, 1, 1);
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', 1.0, height, 0, 0, 1, 1);
    C.SetPos(x + width - 1.0, y);
    C.DrawTile(Texture'Engine.WhiteTexture', 1.0, height, 0, 0, 1, 1);
    C.DrawColor = class'Canvas'.static.MakeColor(220, 235, 245, 255);
    for (i = 0; i < lines.Length; ++i) {
        C.SetPos(x + 8.0, y + 6.0 + i*textHeight);
        C.DrawTextClipped(lines[i]);
    }

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
}

private final function DrawTitle(Canvas C, float x, float y, float w, string title)
{
    DrawBlock(C, x, y, w, LineHeight + 2*VerticalInset, HeaderColor);
    DrawLabel(C, x + Inset, y + VerticalInset, w - 2*Inset, title, LabelColor);
}

private final function DrawRange(Canvas C, float x, float y, float w, int first, int shown, int total)
{
    DrawBlock(C, x, y, w, LineHeight + 2*VerticalInset, PanelColor);
    DrawRight(C, x + w - Inset, y + VerticalInset, (first + 1) $ "-" $ (first + shown) @ "/" @ total, DetailColor);
}

private final function DrawBlock(Canvas C, float x, float y, float w, float h, Color fill)
{
    C.DrawColor = fill;
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', w, h, 0, 0, 1, 1);
}

private final function DrawLabel(Canvas C, float x, float y, float w, string value, Color textColor)
{
    if (w > 0 && value != "") {
        C.DrawColor = textColor;
        C.SetPos(x, y);
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, value, w));
    }
}

private final function DrawRight(Canvas C, float right, float y, string value, Color textColor)
{
    local float width, unused;

    C.TextSize(value, width, unused);
    DrawLabel(C, right - width, y, width + 1, value, textColor);
}

defaultproperties
{
    PanelColor=(R=12,G=12,B=18,A=120)
    HeaderColor=(R=22,G=22,B=29,A=158)
    PlayerColumnHeaderColor=(R=14,G=26,B=43,A=128)
    RowColor=(R=12,G=12,B=18,A=104)
    OddRowColor=(R=22,G=22,B=28,A=116)
    LocalRowColor=(R=37,G=37,B=43,A=146)
    HoverRowColor=(R=32,G=91,B=151,A=180)
    LabelColor=(R=235,G=236,B=240,A=255)
    DetailColor=(R=178,G=181,B=189,A=255)
}
