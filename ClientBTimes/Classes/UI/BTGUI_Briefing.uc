class BTGUI_Briefing extends BTGUI_TabBase;

enum EBriefingAction
{
    BA_Unavailable,
    BA_AlreadyPlaying,
    BA_NoGhost,
    BA_PlayHere,
    BA_SelectLevel,
    BA_EnterLevel,
    BA_RaceGhost,
    BA_PlayMap,
    BA_VoteMap
};

var private automated BTGUI_SectionPanel RecapFrame, ServerFrame, TrophyFrame, WeeklyFrame, ChallengeFrame;
var private automated BTGUI_SectionPanel CurrentTrialFrame;
var private automated GUIScrollTextBox RecapText, ServerText;
var private automated GUIButton LinkButton, WeeklyActionButton, WeeklyRecordsButton, TrophyActionButton, CollectionButton;
var private automated GUIButton CurrentTrialPlayButton, MedalTargetButton;
var private automated GUILabel CurrentTrialPlayLabel;
var private automated BTGUI_PersonalGhostToggle CurrentTrialRaceCheck;
var private automated BTGUI_LevelItemsListBox TrophyList;
var private automated GUIImage WeeklyPreview, CurrentTrialPreview;
var private automated BTGUI_OutlineActionIcon MedalTargetActionIcon;
var private automated GUILabel WelcomeLabel, PreviewStatus, WeeklyTitle, WeeklyAuthor, CurrentTrialPreviewStatus;
var private string WeeklyPersonalBestValue;
var private automated GUIImage RecapMetrics;
var private automated BTGUI_StatCard RankRecapCard, RatingRecapCard, MedalsRecapCard;
var private BTGUI_StatCard SelectedRecapCard;
var private string RecapStandingLabel, RecapStandingValue, RecapRatingValue, RecapMedalsValue;
var private string RecapRankDelta, RecapRankPercent, RecapRatingDelta, RecapMedalDelta;
var private int RecapRankChange, RecapRatingDirection, RecapMedalChange;
var private int HoveredBriefingItem;
var private float RecapLineHeight;
var private float BriefingHoverStartedAt;
var private bool bStackRecapChanges;
var private automated GUILabel WeeklyPersonalBest, WeeklyRank, WeeklyTarget, WeeklyActionFeedback, TrophyActionFeedback;
var private automated GUILabel TrialNameLabel, PersonalBestLabel, PersonalBestTimeLabel, TrialRankLabel, MedalProgressLabel;
var private automated BTGUI_MedalStack EarnedMedalStack, TargetMedalStack;

var private const Texture TrophyIcon;
var private string SelectedTrophyMap, WelcomeText, ActionMap, ActionStatus;
var private BTClient_ClientReplication Client;
var private int DisplayedBriefingSerial, DailyTrophiesEarned, DailyTrophiesTotal;
var private int LastDailyTrophyCountdown, LastTrophyHeaderWidth, LastWelcomeWidth;
var private int PendingActionId, SelectedAchievementIndex;
var private bool bArrivalPresentation, bShowing, bHasWeeklyTrial, bHasServerContent, bWeeklyAction;

delegate OnBriefingLoaded(BTClient_ClientReplication client);
delegate OnCurrentTrialPlayRequested(bool bRacePersonalBest);

event Free()
{
    ClearPendingAction();
    Client = none;
    super.Free();
}

final function SetArrivalPresentation()
{
    bArrivalPresentation = true;
    RecapFrame.Caption = "PLAYER RECAP";
}

function InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    RankRecapCard.OnSelectCard = SelectRecapCard;
    RatingRecapCard.OnSelectCard = SelectRecapCard;
    MedalsRecapCard.OnSelectCard = SelectRecapCard;
    TrophyList.List.OnChange = SelectBriefingItem;
    TrophyList.List.OnClick = OnPingListClick;
    TrophyList.List.OnPreDraw = UpdateBriefingItemHover;
    TrophyList.List.OnDrawItem = DrawBriefingItem;
    TrophyList.List.bDrawSelectionBorder = false;
    TrophyList.List.ContextMenu.OnOpen = OpenBriefingItemMenu;
    TrophyList.List.ContextMenu.OnSelect = PingBriefingItem;
    HoveredBriefingItem = -1;
    class'BTStaticUtils'.static.ApplyCompactScrollBar(TrophyList.MyScrollBar, myController);
    class'BTStaticUtils'.static.ApplyCompactScrollBars(RecapText, myController);
    class'BTStaticUtils'.static.ApplyCompactScrollBars(ServerText, myController);
    myController.RegisterStyle(class'BTClient_STY_BriefingText', true);
    RecapText.MyScrollText.Style = myController.GetStyle("BTBriefingText", RecapText.FontScale);
    ServerText.MyScrollText.Style = RecapText.MyScrollText.Style;
    LinkButton.SetVisibility(false);
    TrophyActionButton.SetVisibility(false);
    CurrentTrialPlayButton.DisableMe();
    CurrentTrialPlayButton.SetVisibility(false);
    CurrentTrialPlayButton.SetFriendlyLabel(CurrentTrialPlayLabel);
    CurrentTrialPlayButton.Caption = "";
    CurrentTrialPlayLabel.SetVisibility(false);
    MedalTargetActionIcon.TargetButton = MedalTargetButton;
    CurrentTrialRaceCheck.SetVisibility(false);
    EarnedMedalStack.ClearMedals();
    TargetMedalStack.ClearMedals();
    ServerFrame.SetVisibility(false);
    CurrentTrialFrame.SetVisibility(false);
    WeeklyActionButton.DisableMe();
    WeeklyRecordsButton.DisableMe();
}

private function SelectRecapCard(BTGUI_StatCard card)
{
    if (SelectedRecapCard != none) {
        SelectedRecapCard.bSelectedCard = false;
    }
    SelectedRecapCard = card;
    card.bSelectedCard = true;
}

private function UpdateRecapCardValues()
{
    local string prefix;

    prefix = "[BestTimes]" @ PlayerOwner().PlayerReplicationInfo.PlayerName $ ":";
    RankRecapCard.StatLabel = RecapStandingLabel;
    RankRecapCard.StatValue = RecapStandingValue;
    RankRecapCard.StatPingText = prefix @ RecapStandingLabel @ RecapStandingValue;
    if (RecapRankPercent != "") {
        RankRecapCard.StatPingText $= " (Top " $ RecapRankPercent $ ")";
    }
    RatingRecapCard.StatLabel = "Rating";
    RatingRecapCard.StatValue = RecapRatingValue;
    RatingRecapCard.StatPingText = prefix @ "Rating" @ RecapRatingValue;
    MedalsRecapCard.StatLabel = "Medals";
    MedalsRecapCard.StatValue = RecapMedalsValue;
    MedalsRecapCard.StatPingText = prefix @ "Medals" @ RecapMedalsValue;
}

private function bool OpenBriefingItemMenu(GUIContextMenu sender)
{
    local GUIVertImageList list;
    local int index;

    list = TrophyList.List;
    index = list.CalculateIndex(true);
    if (!list.IsInClientBounds() || list.ItemsPerPage == 0 || index < 0) {
        return false;
    }
    list.SetIndex(index);
    return GetChatPing(list, list.GetItem()) != "";
}

private function PingBriefingItem(GUIContextMenu sender, int index)
{
    if (index == 0) {
        class'BTGUI_ChatPing'.static.Send(self, GetChatPing(TrophyList.List, TrophyList.List.GetItem()));
    }
}

function string GetChatPing(GUIComponent target, int index)
{
    local BTClient_ClientReplication.sAchievementState achievement;
    local int trophyIndex;

    if (target != TrophyList.List || Client == none || index < 0) {
        return "";
    }
    if (index < Client.BriefingAchievements.Length) {
        achievement = Client.BriefingAchievements[index];
        return "[Achievement]" @ achievement.Title @ "-" @ achievement.Description;
    }
    trophyIndex = index - Client.BriefingAchievements.Length;
    if (trophyIndex < Client.DailyTrophies.Length) {
        return "[Master Trophy]" @ class'BTStaticUtils'.static.TrophyCardTitle(Client.DailyTrophies[trophyIndex].MapName);
    }
    return "";
}

private function bool UpdateBriefingItemHover(Canvas C)
{
    local GUIVertImageList list;
    local int hoverPosition, hoveredItem;

    list = TrophyList.List;
    hoveredItem = -1;
    if (list.IsInClientBounds() && list.ItemsPerPage > 0) {
        hoverPosition = list.CalculateIndex(true);
        if (hoverPosition >= 0 && hoverPosition < list.Elements.Length) {
            hoveredItem = list.Elements[hoverPosition].Item;
        }
    }

    if (hoveredItem != HoveredBriefingItem) {
        HoveredBriefingItem = hoveredItem;
        BriefingHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }

    return false;
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);
    bShowing = bShow;
    if (!bShow) {
        ClearPendingAction();
        ActionStatus = "";
    }
}

private function bool RequestBriefing(Canvas C)
{
    local PlayerController player;

    if (!bShowing) {
        return false;
    }

    player = PlayerOwner();
    if (player == none) {
        return false;
    }
    if (Client == none || Client.bDeleteMe || Client.Owner != player || Client.Level != player.Level) {
        ClearPendingAction();
        Client = class'BTClient_ClientReplication'.static.GetCRI(player.PlayerReplicationInfo);
        DisplayedBriefingSerial = 0;
        SelectedAchievementIndex = -1;
        SelectedTrophyMap = "";
        ActionStatus = "";
        WelcomeLabel.Caption = "Loading your briefing...";
    }
    if (Client != none) {
        if (Client.HasFreshTrialBriefing()) {
            if (DisplayedBriefingSerial != Client.TrialBriefingSerial) {
                DisplayedBriefingSerial = Client.TrialBriefingSerial;
                ReceiveBriefing();
            }
        } else {
            Client.RequestTrialBriefingRefresh();
        }
    }
    UpdateTrialActions();
    LayoutBriefing(C);
    FitWelcomeLabel(C);
    if (PersonalBestLabel.bVisible) {
        FitPersonalBestCaption(C, PersonalBestLabel, class'BTStaticUtils'.default.PersonalBestLabel);
    }
    if (WeeklyPersonalBest.bVisible) {
        FitPersonalBestCaption(C, WeeklyPersonalBest,
            class'BTStaticUtils'.default.PersonalBestLabel @ WeeklyPersonalBestValue);
    }
    UpdateDailyTrophyCountdown(C);
    return false;
}

private function FitPersonalBestCaption(Canvas C, GUILabel label, string caption)
{
    local GUIFont menuFont;
    local Font oldFont;

    menuFont = Controller.GetMenuFont(label.TextFont);
    if (menuFont != none) {
        oldFont = C.Font;
        C.Font = menuFont.GetFont(Controller.ResX);
        label.Caption = class'BTStaticUtils'.static.FitMessageText(C, caption, label.ActualWidth(),, true);
        C.Font = oldFont;
    }
}

private function FitWelcomeLabel(Canvas C)
{
    local int width;
    local GUIFont menuFont;
    local Font oldFont;

    width = int(WelcomeLabel.ActualWidth()) - 4;
    if (DisplayedBriefingSerial == 0 || width <= 0 || width == LastWelcomeWidth) {
        return;
    }

    LastWelcomeWidth = width;
    menuFont = Controller.GetMenuFont(WelcomeLabel.TextFont);
    if (menuFont != none) {
        oldFont = C.Font;
        C.Font = menuFont.GetFont(Controller.ResX);
        WelcomeLabel.Caption = class'BTStaticUtils'.static.FitMessageText(C, WelcomeText, width);
        C.Font = oldFont;
    }
}

private function UpdateDailyTrophyCountdown(Canvas C)
{
    local int remaining, headerWidth;
    local float textWidth, textHeight;
    local string progress, countdown, caption, sectionTitle;
    local Font oldFont;

    if (DisplayedBriefingSerial == 0) {
        return;
    }

    remaining = Max(0, int(Client.DailyTrophiesResetAt - Client.Level.TimeSeconds));
    headerWidth = int(TrophyFrame.ActualWidth()) - 12;
    if (remaining == LastDailyTrophyCountdown && headerWidth == LastTrophyHeaderWidth) {
        return;
    }

    LastDailyTrophyCountdown = remaining;
    LastTrophyHeaderWidth = headerWidth;
    sectionTitle = "TODAY'S TROPHIES";
    if (Client.BriefingAchievements.Length > 0) {
        if (DailyTrophiesTotal == 0) {
            TrophyFrame.Caption = "MAP ACHIEVEMENTS";
            return;
        }
        sectionTitle = "TROPHIES & MAP ACHIEVEMENTS";
    }

    progress = DailyTrophiesEarned $ "/" $ DailyTrophiesTotal;
    countdown = FormatDailyTrophyCountdown(remaining);
    caption = sectionTitle $ "  |  " $ progress $ " EARNED  |  RESET IN " $ countdown;
    oldFont = C.Font;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.TextSize(caption, textWidth, textHeight);
    if (textWidth > headerWidth) {
        caption = sectionTitle $ "  |  " $ progress $ "  |  " $ countdown;
        C.TextSize(caption, textWidth, textHeight);
        if (textWidth > headerWidth) {
            if (Client.BriefingAchievements.Length > 0) {
                caption = "TROPHIES & ACHIEVEMENTS";
            } else {
                caption = "TROPHIES  |  " $ progress $ "  |  " $ countdown;
            }
        }
    }
    C.Font = oldFont;
    TrophyFrame.Caption = caption;
}

private function string FormatDailyTrophyCountdown(int remaining)
{
    local int hours, minutes;

    remaining = Max(0, remaining);
    hours = remaining / 3600;
    minutes = (remaining % 3600) / 60;
    remaining = remaining % 60;
    return Right("0" $ string(hours), 2) $ ":" $ Right("0" $ string(minutes), 2)
        $ ":" $ Right("0" $ string(remaining), 2);
}

private function LayoutBriefing(Canvas C)
{
    local float panelWidth, panelHeight, inset, insetX, insetY, gapX, gapY, headerHeight;
    local float frameLeft, frameTop, bottom, leftWidth, rightX, rightWidth;
    local float summaryHeight, serverHeight, bodyTop, actionHeight, labelHeight, medalTargetWidth, layoutScale;
    local float textTop, textBottom, challengeHeight, metricHeight, metricTop, contentRowHeight, welcomeWidth;
    local float cardWidth, cardGap, cardLeft;
    local bool bShowWelcome, bShowServerFrame;

    panelWidth = ActualWidth();
    panelHeight = ActualHeight();
    if (panelWidth <= 0.0 || panelHeight <= 0.0) {
        return;
    }

    layoutScale = FClamp(panelHeight/420.0, 0.76, 1.0);
    inset = FClamp(panelWidth*0.012, 8.0, 16.0)*layoutScale;
    insetX = inset/panelWidth;
    insetY = inset/panelHeight;
    gapX = FClamp(inset*0.75, 4.0, 12.0)/panelWidth;
    gapY = gapX*panelWidth/panelHeight;
    headerHeight = RecapFrame.HeaderHeight/panelHeight;
    actionHeight = FClamp(panelHeight*0.038, 26.0, 40.0)*layoutScale/panelHeight;
    labelHeight = FClamp(panelHeight*0.035, 21.0, 32.0)*layoutScale/panelHeight;
    frameLeft = insetX;
    frameTop = insetY;
    bottom = 1.0 - insetY;
    leftWidth = (1.0 - 2.0*insetX - gapX)*0.56;
    rightX = frameLeft + leftWidth + gapX;
    if (!bArrivalPresentation) {
        frameLeft = 0.0;
        frameTop = TrialTabFrameTop;
        bottom = TrialTabFrameBottom;
        leftWidth = TrialTabListWidth;
        rightX = TrialTabDetailsLeft;
    }
    rightWidth = 1.0 - frameLeft - rightX;
    bShowWelcome = WelcomeText != "" || WelcomeLabel.Caption != "";
    bShowServerFrame = bHasServerContent || bShowWelcome || MedalTargetButton.bVisible;
    WelcomeLabel.SetVisibility(bShowWelcome);
    metricHeight = GetRecapMetricsHeight(C, (rightWidth - 2.0*insetX)*panelWidth)/panelHeight;
    summaryHeight = FMax(FClamp(panelHeight*0.23, 150.0, 184.0)*layoutScale/panelHeight,
        headerHeight + 2.0*insetY + metricHeight + gapY
        + FMax(30.0*layoutScale, RecapLineHeight + 4.0)/panelHeight);
    summaryHeight = FMin(0.65, summaryHeight);
    serverHeight = summaryHeight;
    if (layoutScale < 1.0) {
        serverHeight = FClamp(panelHeight*0.30, 78.0, 126.0)/panelHeight;
    }
    contentRowHeight = 0.0;
    if (bShowWelcome) {
        contentRowHeight = labelHeight;
    }
    if (MedalTargetButton.bVisible) {
        contentRowHeight = FMax(contentRowHeight, actionHeight);
    }
    if (contentRowHeight > 0.0) {
        serverHeight = FMax(serverHeight, headerHeight + 2.0*insetY
            + contentRowHeight + gapY + 36.0/panelHeight);
    }
    if (LinkButton.bVisible) {
        if (contentRowHeight > 0.0) {
            serverHeight = FMax(serverHeight, headerHeight + 2.0*insetY
                + contentRowHeight + 2.0*gapY + actionHeight + 42.0/panelHeight);
        } else {
            serverHeight = FMax(serverHeight, headerHeight + 2.0*insetY
                + actionHeight + gapY + 42.0/panelHeight);
        }
    }
    summaryHeight = FMax(summaryHeight, serverHeight);
    bodyTop = frameTop + summaryHeight + gapY;

    RecapFrame.SetPosition(rightX, frameTop, rightWidth, summaryHeight);
    textTop = frameTop + insetY + headerHeight;
    textBottom = RecapFrame.WinTop + summaryHeight - insetY;
    metricTop = textTop;
    RecapMetrics.SetPosition(rightX + insetX, metricTop, rightWidth - 2.0*insetX, metricHeight);
    cardGap = 6.0/panelWidth;
    cardLeft = rightX + insetX;
    cardWidth = (rightWidth - 2.0*insetX - 2.0*cardGap)/3.0;
    LayoutRecapCard(RankRecapCard, cardLeft, metricTop, cardWidth, metricHeight);
    LayoutRecapCard(RatingRecapCard, cardLeft + cardWidth + cardGap, metricTop, cardWidth, metricHeight);
    LayoutRecapCard(MedalsRecapCard, cardLeft + 2.0*(cardWidth + cardGap), metricTop, cardWidth, metricHeight);
    metricTop += metricHeight + gapY;
    RecapText.SetPosition(rightX + insetX, metricTop, rightWidth - 2.0*insetX,
        FMax(0.0, textBottom - metricTop));

    ServerFrame.SetVisibility(bShowServerFrame);
    ServerText.SetVisibility(bHasServerContent);
    if (bShowServerFrame) {
        ServerFrame.SetPosition(frameLeft, frameTop, leftWidth, serverHeight);
        textTop = frameTop + insetY + headerHeight;
        medalTargetWidth = 0.0;
        if (MedalTargetButton.bVisible) {
            medalTargetWidth = FMin(leftWidth - 2.0*insetX, 300.0/panelWidth);
        }
        welcomeWidth = leftWidth - 2.0*insetX - medalTargetWidth;
        if (MedalTargetButton.bVisible && bShowWelcome) {
            welcomeWidth -= gapX;
        }
        if (bShowWelcome) {
            WelcomeLabel.SetPosition(frameLeft + insetX, textTop, welcomeWidth, labelHeight);
        }
        if (MedalTargetButton.bVisible) {
            MedalTargetButton.SetPosition(frameLeft + leftWidth - insetX - medalTargetWidth,
                textTop, medalTargetWidth, actionHeight);
        }
        if (contentRowHeight > 0.0) {
            textTop += contentRowHeight + gapY;
        }
        textBottom = frameTop + serverHeight - insetY;
        if (LinkButton.bVisible) {
            textBottom -= actionHeight;
            LinkButton.SetPosition(frameLeft + insetX, textBottom,
                FMin(leftWidth - 2.0*insetX, 200.0/panelWidth), actionHeight);
            textBottom -= gapY;
        }
        if (bHasServerContent) {
            ServerText.SetPosition(frameLeft + insetX, textTop,
                leftWidth - 2.0*insetX, FMax(0.0, textBottom - textTop));
        }
    }

    textTop = frameTop;
    if (bShowServerFrame) {
        textTop += serverHeight + gapY;
    }
    TrophyFrame.SetPosition(frameLeft, textTop, leftWidth, bottom - textTop);
    LayoutTrophies(panelWidth, panelHeight, inset, gapX, gapY, labelHeight, actionHeight);

    if (bHasWeeklyTrial) {
        challengeHeight = FMax((bottom - bodyTop)*0.32,
            headerHeight + 2.0*insetY + gapY + actionHeight + 2.0*labelHeight);
        if (WeeklyActionFeedback.bVisible) {
            challengeHeight += 1.5*labelHeight;
        }
        challengeHeight = FMin((bottom - bodyTop)*0.62, challengeHeight);
        WeeklyFrame.SetPosition(rightX, bodyTop, rightWidth, bottom - bodyTop - challengeHeight - gapY);
        ChallengeFrame.SetPosition(rightX, bottom - challengeHeight, rightWidth, challengeHeight);
        LayoutWeeklyTrial(insetX, insetY, gapX, gapY, labelHeight, actionHeight);
    } else {
        CurrentTrialFrame.SetPosition(rightX, bodyTop, rightWidth, bottom - bodyTop);
        LayoutCurrentTrial(panelWidth, panelHeight, inset, gapX, gapY, labelHeight, actionHeight);
    }
}

private function LayoutRecapCard(BTGUI_StatCard card, float x, float y, float width, float height)
{
    card.SetPosition(x, y, width, height);
    if (card.bVisible != (DisplayedBriefingSerial != 0)) {
        card.SetVisibility(DisplayedBriefingSerial != 0);
    }
}

private function LayoutTrophies(
    float panelWidth,
    float panelHeight,
    float inset,
    float gapX,
    float gapY,
    float labelHeight,
    float actionHeight)
{
    local float x, width, listTop, listHeight, listBottom, buttonTop, buttonWidth;
    local int columns, rows;

    x = TrophyFrame.WinLeft + inset/panelWidth;
    width = TrophyFrame.WinWidth - 2.0*inset/panelWidth;
    listTop = TrophyFrame.WinTop + (TrophyFrame.HeaderHeight + inset)/panelHeight;
    buttonTop = TrophyFrame.WinTop + TrophyFrame.WinHeight - inset/panelHeight - actionHeight;
    listBottom = buttonTop - gapY;
    if (TrophyActionFeedback.bVisible) {
        TrophyActionFeedback.SetPosition(x, buttonTop - 1.5*labelHeight, width, 1.5*labelHeight);
        listBottom = buttonTop - 1.5*labelHeight - gapY;
    }
    listHeight = FMax(0.0, listBottom - listTop);
    TrophyList.SetPosition(x - TrophyList.HorzBorder*0.5/panelWidth,
        listTop - TrophyList.VertBorder*0.5/panelHeight,
        width + TrophyList.HorzBorder/panelWidth, listHeight + TrophyList.VertBorder/panelHeight);

    if (bHasWeeklyTrial && (Client == none || Client.BriefingAchievements.Length == 0)) {
        columns = Clamp(int(width*panelWidth/130.0), 1, 5);
        rows = Max(1, int(listHeight*panelHeight/98.0));
    } else {
        columns = Clamp(int(width*panelWidth/220.0), 1, 2);
        rows = Max(1, int(listHeight*panelHeight/FClamp(panelHeight*0.12, 62.0, 92.0)));
    }
    TrophyList.SetGridSize(columns, rows);

    buttonWidth = width;
    if (TrophyActionButton.bVisible) {
        buttonWidth = (width - gapX)*0.5;
        TrophyActionButton.SetPosition(x, buttonTop, buttonWidth, actionHeight);
    }
    CollectionButton.SetPosition(x + width - buttonWidth, buttonTop, buttonWidth, actionHeight);
}

private function LayoutWeeklyTrial(
    float insetX,
    float insetY,
    float gapX,
    float gapY,
    float labelHeight,
    float actionHeight)
{
    local float x, y, width, height, actionTop, buttonWidth, statsBottom, rowHeight;

    x = WeeklyFrame.WinLeft + insetX;
    width = WeeklyFrame.WinWidth - 2.0*insetX;
    y = WeeklyFrame.WinTop + insetY + WeeklyFrame.HeaderHeight/ActualHeight();
    WeeklyTitle.SetPosition(x, y, width, labelHeight);
    y += labelHeight;
    if (WeeklyAuthor.bVisible) {
        WeeklyAuthor.SetPosition(x, y, width, labelHeight);
        y += labelHeight;
    }
    y += gapY;
    height = FMax(0.0, WeeklyFrame.WinTop + WeeklyFrame.WinHeight - insetY - y);
    WeeklyPreview.SetPosition(x, y, width, height);
    PreviewStatus.SetPosition(x, y, width, height);

    y = ChallengeFrame.WinTop + insetY + ChallengeFrame.HeaderHeight/ActualHeight();
    actionTop = ChallengeFrame.WinTop + ChallengeFrame.WinHeight - insetY - actionHeight;
    statsBottom = actionTop - gapY;
    if (WeeklyActionFeedback.bVisible) {
        statsBottom -= 1.5*labelHeight;
        WeeklyActionFeedback.SetPosition(x, statsBottom, width, 1.5*labelHeight);
    }
    rowHeight = FMin(labelHeight, FMax(0.0, statsBottom - y)*0.5);
    WeeklyPersonalBest.SetPosition(x, y, width*0.66, rowHeight);
    WeeklyRank.SetPosition(x + width*0.66, y, width*0.34, rowHeight);
    WeeklyTarget.SetPosition(x, y + rowHeight, width, rowHeight);
    buttonWidth = (width - gapX)*0.5;
    WeeklyActionButton.SetPosition(x, actionTop, buttonWidth, actionHeight);
    WeeklyRecordsButton.SetPosition(x + buttonWidth + gapX, actionTop, buttonWidth, actionHeight);
}

private function LayoutCurrentTrial(
    float panelWidth,
    float panelHeight,
    float inset,
    float gapX,
    float gapY,
    float labelHeight,
    float actionHeight)
{
    local float x, y, width, bottom, actionTop, previewHeight, labelWidth, medalWidth, targetWidth, playWidth, ghostWidth;

    x = CurrentTrialFrame.WinLeft + inset/panelWidth;
    width = CurrentTrialFrame.WinWidth - 2.0*inset/panelWidth;
    y = CurrentTrialFrame.WinTop + (CurrentTrialFrame.HeaderHeight + inset)/panelHeight;
    bottom = CurrentTrialFrame.WinTop + CurrentTrialFrame.WinHeight - inset/panelHeight;
    TrialNameLabel.SetPosition(x, y, width, labelHeight);
    y += labelHeight + gapY;

    if (CurrentTrialPlayButton.bVisible) {
        actionTop = bottom - actionHeight;
        playWidth = width;
        if (CurrentTrialRaceCheck.bVisible) {
            ghostWidth = FMin(CurrentTrialRaceCheck.GetPreferredWidth(actionHeight*panelHeight)/panelWidth, width*0.5);
            playWidth -= ghostWidth + gapX;
            CurrentTrialRaceCheck.SetPosition(x + width - ghostWidth, actionTop, ghostWidth, actionHeight);
        }
        CurrentTrialPlayButton.SetPosition(x, actionTop, playWidth, actionHeight);
        CurrentTrialPlayLabel.SetPosition(x, actionTop, playWidth, actionHeight);
        bottom = actionTop - gapY;
    }

    previewHeight = FMax(0.0, FMin(width*panelWidth/panelHeight*0.5625, bottom - y - 2.0*labelHeight - gapY));
    CurrentTrialPreview.SetPosition(x, y, width, previewHeight);
    CurrentTrialPreviewStatus.SetPosition(x, y, width, previewHeight);

    y += previewHeight + gapY;
    labelWidth = width*0.43;
    medalWidth = 0.0;
    if (EarnedMedalStack.bVisible) {
        medalWidth = FMin(width*0.22, labelHeight*panelHeight/panelWidth*1.6);
        EarnedMedalStack.SetPosition(x + labelWidth, y, medalWidth, labelHeight);
    }
    PersonalBestLabel.SetPosition(x, y, labelWidth, labelHeight);
    PersonalBestTimeLabel.SetPosition(x + labelWidth + medalWidth, y, width - labelWidth - medalWidth, labelHeight);

    y += labelHeight;
    targetWidth = 0.0;
    if (TargetMedalStack.bVisible) {
        targetWidth = FMin(width*0.20, labelHeight*panelHeight/panelWidth*1.6);
        TargetMedalStack.SetPosition(x + width - targetWidth, y, targetWidth, labelHeight);
        targetWidth += gapX;
    }
    TrialRankLabel.SetPosition(x, y, labelWidth, labelHeight);
    MedalProgressLabel.SetPosition(x + labelWidth, y, width - labelWidth - targetWidth, labelHeight);
}

private function float GetRecapMetricsHeight(Canvas C, float availableWidth)
{
    local GUIFont menuFont;
    local Font oldFont;
    local float cardWidth, textWidth, rankTextWidth, iconTextWidth, iconSize, inset;

    bStackRecapChanges = false;
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont == none) {
        return 38.0;
    }

    cardWidth = (availableWidth - 12.0)/3.0;
    oldFont = C.Font;
    C.Font = menuFont.GetFont(Controller.ResX);
    C.StrLen("Ag", textWidth, RecapLineHeight);
    inset = 10.0;
    iconSize = FMin(32.0, cardWidth*0.24);
    rankTextWidth = FMax(0.0, cardWidth - inset - 12.0);
    iconTextWidth = FMax(0.0, cardWidth - inset - iconSize - 24.0);
    bStackRecapChanges = RecapMetricNeedsStack(C, RecapStandingLabel, RecapStandingValue,
        RecapRankDelta, rankTextWidth, RecapRankPercent != "")
        || RecapMetricNeedsStack(C, "Rating", RecapRatingValue, RecapRatingDelta, iconTextWidth, false)
        || RecapMetricNeedsStack(C, "Medals", RecapMedalsValue, RecapMedalDelta, iconTextWidth, true);
    C.Font = oldFont;
    if (bStackRecapChanges) {
        return 18.0 + 3.0*RecapLineHeight;
    }

    return 15.0 + 2.0*RecapLineHeight;
}

private function bool RecapMetricNeedsStack(
    Canvas C,
    string label,
    string value,
    string change,
    float width,
    bool bForceWrap)
{
    local float labelWidth, valueWidth, changeWidth, textHeight;

    if (change == "") {
        return false;
    }

    if (bForceWrap) {
        return true;
    }

    C.StrLen(label, labelWidth, textHeight);
    C.StrLen(value, valueWidth, textHeight);
    C.StrLen(change, changeWidth, textHeight);
    return labelWidth + 5.0 + valueWidth + 5.0 + changeWidth > width;
}

private function bool DrawRecapMetrics(Canvas C)
{
    local float x, y, width, height, gap;
    local Font oldFont;
    local Color oldColor;
    local byte oldStyle;
    local GUIFont menuFont;

    if (DisplayedBriefingSerial == 0) {
        return true;
    }

    x = RecapMetrics.ActualLeft();
    y = RecapMetrics.ActualTop();
    gap = 6.0;
    width = (RecapMetrics.ActualWidth() - 2.0*gap)/3.0;
    height = RecapMetrics.ActualHeight();
    if (width <= 0.0 || height <= 0.0) {
        return true;
    }
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont == none) {
        return true;
    }

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    C.Font = menuFont.GetFont(Controller.ResX);
    C.Style = 1;
    DrawRecapMetric(C, x, y, width, height, RecapStandingLabel, RecapStandingValue,
        RecapRankDelta, RecapRankChange, true, none, RecapRankPercent != "", "TOP", RecapRankPercent,
        RankRecapCard.IsInBounds());
    DrawRecapMetric(C, x + width + gap, y, width, height, "Rating", RecapRatingValue,
        RecapRatingDelta, RecapRatingDirection, false, Texture'DossierRatingIcon', false, "", "",
        RatingRecapCard.IsInBounds());
    DrawRecapMetric(C, x + 2.0*(width + gap), y, width, height, "Medals", RecapMedalsValue,
        RecapMedalDelta, RecapMedalChange, false, class'BTClient_Resources'.default.MedalsEarnedIcon,
        true, "", "", MedalsRecapCard.IsInBounds());
    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    return true;
}

private function DrawRecapMetric(
    Canvas C,
    float x,
    float y,
    float width,
    float height,
    string label,
    string value,
    string change,
    int direction,
    optional bool bStanding,
    optional Material Icon,
    optional bool bForceWrapValue,
    optional string rightLabel,
    optional string rightValue,
    optional bool bHovered)
{
    local float changeWidth, labelWidth, valueTextWidth, textHeight;
    local float inset, labelY, valueY, changeY, valueWidth, contentWidth, valueRight;
    local float valueX, labelAvailable, rightPanelWidth, rightPanelX, rightTextWidth;
    local bool bWrapValue;

    valueRight = class'BTStaticUtils'.static.DrawMetricCardBase(C, x, y, width, height, Icon,
        bStanding || label == "Rating", bHovered);
    inset = 10.0;
    if (rightValue != "") {
        rightPanelWidth = FMin(58.0, width*0.36);
        rightPanelX = x + width - rightPanelWidth;
        class'BTStaticUtils'.static.DrawCardFill(C, rightPanelX, y, rightPanelWidth, height,
            class'BTStaticUtils'.default.FeaturedCardIconBackgroundColor, true);
        valueRight = rightPanelX - 10.0;
    }
    contentWidth = FMax(0.0, valueRight - x - inset);
    C.StrLen(label, labelWidth, textHeight);
    C.StrLen(value, valueTextWidth, textHeight);
    changeWidth = 0.0;
    if (change != "") {
        C.StrLen(change, changeWidth, textHeight);
    }

    bWrapValue = bForceWrapValue || (labelWidth + 5.0 + valueTextWidth
        + int(change != "")*(5.0 + changeWidth) > contentWidth);
    if (bWrapValue) {
        labelY = y + 8.0;
        valueWidth = contentWidth;
        if (change != "") {
            valueY = labelY + RecapLineHeight + 3.0;
            changeY = valueY + RecapLineHeight + 3.0;
        } else {
            valueY = y + height - RecapLineHeight - 4.0;
            changeY = valueY;
            if (change != "") {
                valueWidth = FMax(0.0, valueRight - changeWidth - 5.0 - (x + inset));
            }
        }

        C.DrawColor = class'BTStaticUtils'.default.LabelColor;
        if (bStanding) {
            C.DrawColor = class'BTStaticUtils'.default.LabelAccentColor;
        }
        C.SetPos(x + inset, labelY);
        labelAvailable = contentWidth;
        if (rightValue != "") {
            C.StrLen(rightLabel, rightTextWidth, textHeight);
            labelAvailable = FMax(0.0, contentWidth - rightTextWidth - 6.0);
        }
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, label, labelAvailable));
        if (rightValue != "") {
            C.DrawColor = class'BTStaticUtils'.default.StatCardNoteColor;
            rightLabel = class'BTStaticUtils'.static.FitMessageText(C, rightLabel, rightPanelWidth - 8.0);
            C.StrLen(rightLabel, rightTextWidth, textHeight);
            C.SetPos(rightPanelX + (rightPanelWidth - rightTextWidth)*0.5, labelY);
            C.DrawTextClipped(rightLabel);
        }

        C.DrawColor = class'BTStaticUtils'.default.ValueColor;
        if (label == "Rating" || (bStanding && Left(value, 1) != "#")) {
            C.DrawColor = class'BTStaticUtils'.default.RatingLabelColor;
        }
        if (bStanding && Left(value, 1) == "#") {
            C.DrawColor = class'Canvas'.static.MakeColor(255, 212, 92, 255);
        }
        C.SetPos(x + inset, valueY);
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, value, valueWidth));

        if (rightValue != "") {
            C.DrawColor = class'BTStaticUtils'.default.StatCardNoteColor;
            rightValue = class'BTStaticUtils'.static.FitMessageText(C, rightValue, rightPanelWidth - 8.0);
            C.StrLen(rightValue, rightTextWidth, textHeight);
            C.SetPos(rightPanelX + (rightPanelWidth - rightTextWidth)*0.5, valueY);
            C.DrawTextClipped(rightValue);
        }

        if (change != "") {
            if (direction > 0) {
                C.DrawColor = class'BTStaticUtils'.default.PersonalBestColor;
            } else {
                C.DrawColor = class'Canvas'.static.MakeColor(239, 156, 156, 255);
            }
            C.SetPos(x + inset, changeY);
            C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, change, contentWidth));
        }
        return;
    }

    labelY = y + FMax(0.0, (height - RecapLineHeight)*0.5);
    valueY = labelY;
    valueX = valueRight - valueTextWidth;
    if (change != "") {
        valueX -= changeWidth + 5.0;
        C.StrLen(change, changeWidth, textHeight);
        if (direction > 0) {
            C.DrawColor = class'BTStaticUtils'.default.PersonalBestColor;
        } else {
            C.DrawColor = class'Canvas'.static.MakeColor(239, 156, 156, 255);
        }
        C.SetPos(valueRight - changeWidth, valueY);
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, change, changeWidth));
    }

    labelAvailable = FMax(0.0, valueX - (x + inset) - 5.0);
    C.DrawColor = class'BTStaticUtils'.default.LabelColor;
    if (bStanding) {
        C.DrawColor = class'BTStaticUtils'.default.LabelAccentColor;
    }
    C.SetPos(x + inset, labelY);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, label, labelAvailable));

    C.DrawColor = class'BTStaticUtils'.default.ValueColor;
    if (label == "Rating" || (bStanding && Left(value, 1) != "#")) {
        C.DrawColor = class'BTStaticUtils'.default.RatingLabelColor;
    }
    if (bStanding && Left(value, 1) == "#") {
        C.DrawColor = class'Canvas'.static.MakeColor(255, 212, 92, 255);
    }
    C.SetPos(FMax(x + inset, valueX), valueY);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, value, valueTextWidth));
}

private function ReceiveBriefing()
{
    local BTClient_ClientReplication.sTrialBriefing briefing;
    local CacheManager.MapRecord previewRecord;
    local string text;
    local float medalGap;
    local int remaining;
    local int topPercent;
    local bool bHasLink, bHasWeekly, bHasChanges;

    if (!bShowing || Client == none) {
        return;
    }

    briefing = Client.TrialBriefing;
    EarnedMedalStack.ClearMedals();
    TargetMedalStack.ClearMedals();
    WelcomeText = "Welcome" $ Eval(briefing.Recap.bHasBaseline, " back, ", ", ")
        $ PlayerOwner().PlayerReplicationInfo.PlayerName;
    WelcomeLabel.Caption = WelcomeText;
    LastWelcomeWidth = 0;
    RecapStandingLabel = "Rank";
    RecapStandingValue = "Unranked";
    RecapRatingValue = "Pending";
    RecapRankDelta = "";
    RecapRankPercent = "";
    RecapRatingDelta = "";
    RecapMedalDelta = "";
    RecapRankChange = briefing.Recap.RankChange;
    RecapRatingDirection = int(briefing.Recap.RatingChange > 0.0) - int(briefing.Recap.RatingChange < 0.0);
    RecapMedalChange = briefing.Recap.MedalChange;
    RecapMedalsValue = string(briefing.Recap.Medals);

    remaining = Max(0, briefing.RequiredRecords - briefing.RankedRecords);
    if (briefing.Rank > 0) {
        RecapStandingValue = "#" $ briefing.Rank;
        RecapRatingValue = string(briefing.Rating);
        if (briefing.RankedPlayersCount > 0) {
            topPercent = Min((briefing.Rank*100 - 1)/briefing.RankedPlayersCount + 1, 100);
            RecapRankPercent = string(topPercent) $ "%";
        }
        if (RecapRankChange != 0) {
            RecapRankDelta = Eval(RecapRankChange < 0, "+", "") $ (-RecapRankChange);
        }
        if (Abs(briefing.Recap.RatingChange) >= 0.01) {
            RecapRatingDelta = SignedNumber(briefing.Recap.RatingChange);
        }
    } else if (briefing.RequiredRecords > 0 && remaining > 0) {
        RecapStandingLabel = "Qualification";
        RecapStandingValue = briefing.RankedRecords $ "/" $ briefing.RequiredRecords;
        text = remaining @ "ranked records to qualify";
    } else if (briefing.RequiredRecords <= 0) {
        RecapRatingValue = "Unavailable";
    }
    if (RecapMedalChange != 0) {
        RecapMedalDelta = Eval(RecapMedalChange > 0, "+", "") $ RecapMedalChange;
    }
    if (briefing.Recap.PersonalBests > 0) {
        if (text != "") {
            text $= "|";
        }
        text $= "New personal bests +" $ briefing.Recap.PersonalBests;
    }
    if (briefing.Recap.LostLeads > 0) {
        if (text != "") {
            text $= "|";
        }
        text $= "Map leads lost " $ briefing.Recap.LostLeads $ briefing.Recap.LostMaps;
    }
    bHasChanges = RecapRankDelta != "" || RecapRatingDelta != "" || RecapMedalDelta != "";
    if (text == "" && briefing.Recap.bHasBaseline && !bHasChanges) {
        text = "No ranking changes since your last visit.";
    }
    RecapText.MyScrollText.SetContent(text);
    UpdateRecapCardValues();

    text = briefing.ServerName;
    if (briefing.Headline != "") {
        text $= "|" $ briefing.Headline;
    }
    if (briefing.Message != "") {
        text $= "|" $ Repl(briefing.Message, "\\n", "|");
    }
    ServerText.MyScrollText.SetContent(text);
    bHasLink = IsWebURL(briefing.LinkURL);
    LinkButton.SetVisibility(bHasLink);
    LinkButton.Caption = Eval(briefing.LinkLabel != "", briefing.LinkLabel, "Server Link");
    bHasServerContent = text != "" || bHasLink;

    TrialNameLabel.Caption = Eval(briefing.ImproveLevel != "", briefing.ImproveLevel, briefing.CurrentMap);
    CurrentTrialPreview.Image = FindMapScreenshot(briefing.CurrentMap);
    if (CurrentTrialPreview.Image == none && PlayerOwner() != none) {
        CurrentTrialPreview.Image = PlayerOwner().Level.Screenshot;
    }
    if (CurrentTrialPreview.Image == none && briefing.ImproveLevel != ""
        && !(briefing.ImproveLevel ~= briefing.CurrentMap)) {
        CurrentTrialPreview.Image = FindMapScreenshot(briefing.ImproveLevel);
    }
    CurrentTrialPreviewStatus.Caption = "No screenshot available";
    CurrentTrialPlayLabel.Caption = Caps(Eval(!briefing.bImprove, "Join", Eval(briefing.bHasImproveRecord, "Improve", "Play")));
    CurrentTrialPlayLabel.Style = Controller.GetStyle("BTPrimaryButton", CurrentTrialPlayLabel.FontScale);
    CurrentTrialPlayButton.Style = Controller.GetStyle("BTPrimaryButton", CurrentTrialPlayButton.FontScale);
    PersonalBestLabel.Caption = "Personal Best";
    if (briefing.bImprove) {
        if (briefing.bHasImproveRecord) {
            EarnedMedalStack.SetMedalMask(briefing.ImproveMedalMask);
            PersonalBestTimeLabel.Caption = class'BTClient_Interaction'.static.FormatTimeCompact(
                briefing.ImprovePersonalTime);
            PersonalBestLabel.TextColor = class'BTStaticUtils'.default.PersonalBestColor;
            PersonalBestTimeLabel.TextColor = class'BTStaticUtils'.default.PersonalBestColor;
        } else {
            PersonalBestTimeLabel.Caption = "Not set";
            PersonalBestLabel.TextColor = class'Canvas'.static.MakeColor(198, 220, 236, 255);
            PersonalBestTimeLabel.TextColor = class'Canvas'.static.MakeColor(164, 181, 192, 255);
        }
        TrialRankLabel.Caption = Eval(briefing.ImproveRank > 0, "Map rank #" $ briefing.ImproveRank, "Unranked");
        if (briefing.ImproveTargetTime > 0.0) {
            TargetMedalStack.SetMedalByName(briefing.ImproveMedal);
            if (briefing.bHasImproveRecord) {
                medalGap = briefing.ImprovePersonalTime - briefing.ImproveTargetTime;
                if (medalGap > 0.0) {
                    MedalProgressLabel.Caption = ColorMedalDelta(
                        class'BTClient_Interaction'.static.FormatTimeCompact(medalGap),
                        MedalProgressLabel.TextColor) @ "to" @ ColorMedalName(briefing.ImproveMedal, MedalProgressLabel.TextColor);
                } else {
                    MedalProgressLabel.Caption = ColorMedalName(briefing.ImproveMedal, MedalProgressLabel.TextColor) @ "target reached";
                }
            } else {
                MedalProgressLabel.Caption = ColorMedalName(briefing.ImproveMedal, MedalProgressLabel.TextColor) @ "target"
                    @ class'BTClient_Interaction'.static.FormatTimeCompact(briefing.ImproveTargetTime);
            }
        } else {
            MedalProgressLabel.Caption = Eval(briefing.bHasImproveRecord,
                "Beat your best time", "Set a personal best");
        }
    } else {
        PersonalBestTimeLabel.Caption = "Unavailable";
        PersonalBestLabel.TextColor = class'Canvas'.static.MakeColor(198, 220, 236, 255);
        PersonalBestTimeLabel.TextColor = class'Canvas'.static.MakeColor(164, 181, 192, 255);
        TrialRankLabel.Caption = "Trial rank";
        MedalProgressLabel.Caption = "Progress shown on trials";
    }

    PopulateBriefingItems();

    WeeklyPreview.Image = none;
    WeeklyAuthor.Caption = "";
    bHasWeekly = briefing.WeeklyMap != "";
    bHasWeeklyTrial = bHasWeekly;
    WeeklyTitle.Caption = briefing.WeeklyMap;
    if (briefing.PreviewMap != "") {
        previewRecord = class'CacheManager'.static.GetMapRecord(briefing.PreviewMap);
        if (previewRecord.ScreenshotRef != "") {
            WeeklyPreview.Image = Material(DynamicLoadObject(previewRecord.ScreenshotRef, class'Material', true));
        }
        if (previewRecord.Author != "") {
            WeeklyAuthor.Caption = "By" @ previewRecord.Author;
        }
    }
    SetWeeklyLayout(bHasWeekly);
    CurrentTrialRaceCheck.SetVisibility(CurrentTrialPlayButton.bVisible && briefing.bCanRacePersonalBest);

    if (bHasWeekly) {
        WeeklyRecordsButton.EnableMe();
        WeeklyPersonalBestValue = Eval(briefing.WeeklyRank > 0,
            class'BTClient_Interaction'.static.FormatTimeCompact(briefing.PersonalTime), "Not set");
        WeeklyRank.Caption = Eval(briefing.WeeklyRank > 0, "Rank #" $ briefing.WeeklyRank, "Unranked");
        WeeklyTarget.Caption = FormatWeeklyTarget(briefing);
    }
    OnBriefingLoaded(Client);
}

private function string ColorMedalDelta(string timeText, Color baseColor)
{
    return $class'BTClient_Interaction'.default.TimeCheckColor $ "-" $ timeText $ $baseColor;
}

private function string ColorMedalName(string medalName, Color baseColor)
{
    local int tier;

    for (tier = 1; tier <= 6; ++tier) {
        if (medalName == class'BTStaticUtils'.static.GetRecordMedalName(tier)) {
            return $class'BTStaticUtils'.default.RecordMedalColors[tier] $ medalName $ $baseColor;
        }
    }
    return medalName;
}

private function string FormatWeeklyTarget(BTClient_ClientReplication.sTrialBriefing briefing)
{
    local float gap;
    local string timeText;

    if (!briefing.bWeeklyRanked) {
        return "Medals available once the trial is ranked";
    }
    if (briefing.WeeklyRank == 1) {
        return ColorMedalName("Gold", WeeklyTarget.TextColor) @ "time held";
    }
    if (briefing.TargetTime <= 0.0) {
        return Eval(briefing.WeeklyRank > 0, "All medal tiers earned", "Set the first time");
    }
    if (briefing.WeeklyRank == 0) {
        return ColorMedalName(briefing.TargetMedal, WeeklyTarget.TextColor) @ "target" @ class'BTClient_Interaction'.static.FormatTimeCompact(briefing.TargetTime);
    }
    gap = FMax(0.0, briefing.PersonalTime - briefing.TargetTime);
    timeText = class'BTClient_Interaction'.static.FormatTimeCompact(gap, true);
    if (InStr(timeText, ":") < 0) {
        timeText $= "s";
    }
    return ColorMedalName(briefing.TargetMedal, WeeklyTarget.TextColor) @ "|" @ ColorMedalDelta(timeText, WeeklyTarget.TextColor) @ "faster";
}

private function Material FindMapScreenshot(string mapName)
{
    local CacheManager.MapRecord mapRecord;
    local LevelInfo mapInfo;
    local Material screenshot;

    if (mapName == "") {
        return none;
    }

    mapRecord = class'CacheManager'.static.GetMapRecord(mapName);
    if (mapRecord.ScreenshotRef != "") {
        screenshot = Material(DynamicLoadObject(mapRecord.ScreenshotRef, class'Material', true));
    }
    if (screenshot == none) {
        mapInfo = LevelInfo(DynamicLoadObject(mapName $ ".LevelInfo0", class'LevelInfo', true));
        if (mapInfo != none) {
            screenshot = mapInfo.Screenshot;
        }
    }

    return screenshot;
}

private function SetWeeklyLayout(bool bHasWeekly)
{
    local bool bShowTrialAction;

    WeeklyFrame.SetVisibility(bHasWeekly);
    CurrentTrialFrame.SetVisibility(!bHasWeekly);
    TrialNameLabel.SetVisibility(!bHasWeekly);
    PersonalBestLabel.SetVisibility(!bHasWeekly);
    PersonalBestTimeLabel.SetVisibility(!bHasWeekly);
    TrialRankLabel.SetVisibility(!bHasWeekly);
    MedalProgressLabel.SetVisibility(!bHasWeekly);
    PreviewStatus.SetVisibility(bHasWeekly && WeeklyPreview.Image == none);
    CurrentTrialPreview.SetVisibility(!bHasWeekly);
    CurrentTrialPreviewStatus.SetVisibility(!bHasWeekly && CurrentTrialPreview.Image == none);
    bShowTrialAction = bArrivalPresentation && !bHasWeekly;
    CurrentTrialPlayButton.SetVisibility(bShowTrialAction);
    CurrentTrialPlayLabel.SetVisibility(bShowTrialAction);
    if (bShowTrialAction) {
        CurrentTrialPlayButton.EnableMe();
    } else {
        CurrentTrialPlayButton.DisableMe();
    }
    WeeklyPreview.SetVisibility(bHasWeekly);
    WeeklyTitle.SetVisibility(bHasWeekly);
    WeeklyAuthor.SetVisibility(bHasWeekly && WeeklyAuthor.Caption != "");
    ChallengeFrame.SetVisibility(bHasWeekly);
    WeeklyPersonalBest.SetVisibility(bHasWeekly);
    WeeklyRank.SetVisibility(bHasWeekly);
    WeeklyTarget.SetVisibility(bHasWeekly);
    WeeklyActionButton.SetVisibility(bHasWeekly);
    WeeklyRecordsButton.SetVisibility(bHasWeekly);
    EarnedMedalStack.SetVisibility(!bHasWeekly && EarnedMedalStack.HasMedals());
    TargetMedalStack.SetVisibility(!bHasWeekly && TargetMedalStack.HasMedals());
}

private function bool PlayCurrentTrial(GUIComponent sender)
{
    OnCurrentTrialPlayRequested(CurrentTrialRaceCheck.bVisible && CurrentTrialRaceCheck.bRacePersonalBest);
    return true;
}

private function PopulateBriefingItems()
{
    local GUIVertImageList list;
    local Material icon;
    local string previousTrophy;
    local int i, selectedIndex, achievementCount;

    list = TrophyList.List;
    previousTrophy = SelectedTrophyMap;
    achievementCount = Client.BriefingAchievements.Length;
    if (SelectedAchievementIndex >= 0 && SelectedAchievementIndex < achievementCount) {
        selectedIndex = SelectedAchievementIndex;
    }

    list.Clear();
    for (i = 0; i < achievementCount; ++i) {
        icon = Material(DynamicLoadObject(Client.BriefingAchievements[i].Icon, class'Material', true));
        if (icon == none) {
            icon = class'BTUI_AchievementState'.default.AchievementDefaultIcon;
        }
        list.Add(icon, i, 0);
    }

    DailyTrophiesEarned = 0;
    DailyTrophiesTotal = Client.DailyTrophies.Length;
    for (i = 0; i < DailyTrophiesTotal; ++i) {
        list.Add(TrophyIcon, achievementCount + i, 0);
        if (Client.DailyTrophies[i].bEarned) {
            ++DailyTrophiesEarned;
        }
        if (Client.DailyTrophies[i].MapName == previousTrophy) {
            selectedIndex = achievementCount + i;
        }
    }

    LastDailyTrophyCountdown = -1;
    if (list.ItemCount > 0) {
        list.SetIndex(selectedIndex);
    }
    SelectBriefingItem(list);
}

private function DrawBriefingItem(
    Canvas C,
    int item,
    float X,
    float Y,
    float W,
    float H,
    bool bSelected,
    bool bPending)
{
    local GUIVertImageList list;
    local int relativeItem, achievementCount, trophyIndex;
    local bool bHovered;
    local float hoverAge;

    if (Client == none || item < 0) {
        return;
    }

    achievementCount = Client.BriefingAchievements.Length;
    if (item >= achievementCount + Client.DailyTrophies.Length) {
        return;
    }

    list = TrophyList.List;
    relativeItem = item - list.Top;
    if (relativeItem < 0 || relativeItem >= list.NoVisibleRows * list.NoVisibleCols) {
        return;
    }

    X = list.ClientBounds[0] + (relativeItem % list.NoVisibleCols)*list.ItemWidth + list.HorzBorder*0.5;
    Y = list.ClientBounds[1] + (relativeItem / list.NoVisibleCols)*list.ItemHeight + list.VertBorder*0.5;
    W = FMin(list.ItemWidth - list.HorzBorder, list.ClientBounds[2] - X);
    H = FMin(list.ItemHeight - list.VertBorder, list.ClientBounds[3] - Y);
    bHovered = (item == HoveredBriefingItem);
    hoverAge = PlayerOwner().Level.TimeSeconds - BriefingHoverStartedAt;

    if (item < achievementCount) {
        class'BTGUI_Achievements'.static.DrawAchievementCard(
            C,
            Client.BriefingAchievements[item],
            list.Elements[item].Image,
            X,
            Y,
            W,
            H,
            bSelected || bPending,
            true,
            false,
            none,
            bHovered,
            hoverAge);
    } else {
        trophyIndex = item - achievementCount;
        class'BTStaticUtils'.static.DrawTrophyCard(
            C,
            TrophyIcon,
            class'BTStaticUtils'.static.TrophyCardTitle(Client.DailyTrophies[trophyIndex].MapName),
            X,
            Y,
            W,
            H,
            Client.DailyTrophies[trophyIndex].bEarned,
            bSelected || bPending,
            bHasWeeklyTrial && achievementCount == 0,
            "EARNED",
            "READY",
            Repl(Client.DailyTrophies[trophyIndex].Description, Client.DailyTrophies[trophyIndex].MapName,
                class'BTStaticUtils'.static.TrophyCardTitle(Client.DailyTrophies[trophyIndex].MapName)),
            none,
            bHovered,
            hoverAge);
    }
}

private function string SignedNumber(float value)
{
    if (value > 0.0) {
        return "+" $ value;
    }
    return string(value);
}

private function SelectBriefingItem(GUIComponent sender)
{
    local int item, achievementCount;
    local BTClient_ClientReplication.sDailyTrophy trophy;
    local BTClient_ClientReplication.sAchievementState achievement;

    SelectedTrophyMap = "";
    SelectedAchievementIndex = -1;
    CollectionButton.Caption = "My Trophies";
    CollectionButton.SetHint("Open your trophy collection.");
    item = TrophyList.List.GetItem();
    if (Client != none) {
        achievementCount = Client.BriefingAchievements.Length;
    }
    if (Client == none || item < 0 || item >= achievementCount + Client.DailyTrophies.Length) {
        TrophyList.SetHint("");
        return;
    }

    if (item < achievementCount) {
        achievement = Client.BriefingAchievements[item];
        SelectedAchievementIndex = item;
        CollectionButton.Caption = "My Achievements";
        CollectionButton.SetHint("Open your achievements.");
        TrophyList.SetHint(achievement.Title);
        return;
    }

    trophy = Client.DailyTrophies[item - achievementCount];
    SelectedTrophyMap = trophy.MapName;
    TrophyList.SetHint(trophy.MapName);
}

private function EBriefingAction GetTrialAction(string travelMap, bool bWeekly)
{
    local PlayerController player;
    local BTClient_LevelReplication activeLevel;
    local bool bPlaying;

    player = PlayerOwner();
    if (Client == none || DisplayedBriefingSerial == 0 || travelMap == "" || player == none
        || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bOnlySpectator) {
        return BA_Unavailable;
    }
    if (!(travelMap ~= Client.TrialBriefing.CurrentMap)) {
        if (player.Level.NetMode == NM_Standalone) {
            return BA_PlayMap;
        }
        return BA_VoteMap;
    }
    if (Client.MRI == none) {
        return BA_Unavailable;
    }
    bPlaying = player.Pawn != none && player.Pawn.Health > 0;
    activeLevel = Client.PlayingLevel;
    if (activeLevel == none) {
        activeLevel = Client.MRI.MapLevel;
    }
    if (bWeekly && activeLevel != none && activeLevel.MapIndex + 1 == Client.TrialBriefing.WeeklyMapId && bPlaying) {
        if (Client.TrialBriefing.GhostPlayerId > 0) {
            return BA_RaceGhost;
        }
        return BA_NoGhost;
    }
    if (bWeekly && !(Client.TrialBriefing.WeeklyMap ~= travelMap)
        && (activeLevel == none || activeLevel.MapIndex + 1 != Client.TrialBriefing.WeeklyMapId)) {
        return BA_EnterLevel;
    }
    if (activeLevel == none && Client.TrialBriefing.bImprove) {
        return BA_SelectLevel;
    }
    if (bPlaying) {
        return BA_AlreadyPlaying;
    }
    return BA_PlayHere;
}

private function UpdateTrialActions()
{
    local EBriefingAction trophyAction;

    TrophyActionButton.SetVisibility(SelectedTrophyMap != "");
    if (TrophyActionButton.bVisible) {
        trophyAction = GetTrialAction(SelectedTrophyMap, false);
        SetTrialActionButton(TrophyActionButton, trophyAction);
        if (trophyAction == BA_PlayMap) {
            TrophyActionButton.Caption = "Play " $ class'BTStaticUtils'.static.TrophyCardTitle(SelectedTrophyMap);
            TrophyActionButton.SetHint("Play " $ SelectedTrophyMap);
        }
    }
    if (bHasWeeklyTrial && Client != none) {
        SetTrialActionButton(WeeklyActionButton, GetTrialAction(Client.TrialBriefing.PreviewMap, true));
    }
    WeeklyActionFeedback.Caption = ActionStatus;
    WeeklyActionFeedback.SetVisibility(bHasWeeklyTrial && bWeeklyAction && ActionStatus != ""
        && Client != none && Client.TrialBriefing.WeeklyMap == ActionMap);
    TrophyActionFeedback.Caption = ActionStatus;
    TrophyActionFeedback.SetVisibility(!bWeeklyAction && ActionStatus != "" && SelectedTrophyMap == ActionMap);
}

private function SetTrialActionButton(GUIButton button, EBriefingAction action)
{
    button.StyleName = Eval(
        action == BA_RaceGhost || action == BA_PlayMap || action == BA_VoteMap,
        "BTSecondaryButton",
        "BTButton"
    );
    button.Style = Controller.GetStyle(button.StyleName, button.FontScale);

    switch (action) {
        case BA_PlayHere: button.Caption = "Play Here"; break;
        case BA_SelectLevel: button.Caption = "Select Level"; break;
        case BA_EnterLevel: button.Caption = "Enter Level"; break;
        case BA_RaceGhost: button.Caption = "Race Ghost"; break;
        case BA_PlayMap: button.Caption = "Play Map"; break;
        case BA_VoteMap: button.Caption = "Vote for Map"; break;
        case BA_AlreadyPlaying: button.Caption = "Already Playing"; break;
        case BA_NoGhost: button.Caption = "No Ghost"; break;
        default: button.Caption = "Unavailable"; break;
    }
    if (PendingActionId != 0 || action == BA_Unavailable || action == BA_AlreadyPlaying || action == BA_NoGhost) {
        if (button.MenuState != MSAT_Disabled) {
            button.DisableMe();
        }
    } else if (button.MenuState == MSAT_Disabled) {
        button.EnableMe();
    }
}

private function bool PlayTrial(GUIComponent sender)
{
    local GUIController menuController;
    local EBriefingAction action;

    if (Client == none || PendingActionId != 0) {
        return false;
    }
    bWeeklyAction = sender == WeeklyActionButton;
    if (bWeeklyAction) {
        action = GetTrialAction(Client.TrialBriefing.PreviewMap, true);
    } else {
        action = GetTrialAction(SelectedTrophyMap, false);
    }
    switch (action) {
        case BA_SelectLevel:
            menuController = Controller;
            menuController.CloseAll(false, true);
            return menuController.OpenMenu(string(class'BTGUI_LevelMenu'));
        case BA_RaceGhost:
            PlayerOwner().ConsoleCommand("mutate recordghost" @ Client.TrialBriefing.WeeklyMapId
                @ Client.TrialBriefing.GhostPlayerId);
            Controller.CloseAll(false, true);
            return true;
        case BA_Unavailable:
        case BA_AlreadyPlaying:
        case BA_NoGhost:
            return false;
    }

    PendingActionId = ++Client.BriefingActionSerial;
    Client.OnBriefingActionResult = FinishTrialAction;
    SetTimer(8.0);
    ActionStatus = Eval(action == BA_VoteMap, "Submitting vote...", "Starting trial...");
    if (bWeeklyAction) {
        ActionMap = Client.TrialBriefing.WeeklyMap;
        Client.ServerPlayBriefingTrial(PendingActionId);
    } else {
        ActionMap = SelectedTrophyMap;
        Client.ServerPlayBriefingTrial(PendingActionId, SelectedTrophyMap);
    }
    return true;
}

private function FinishTrialAction(int requestId, string status)
{
    if (PendingActionId == 0 || requestId != PendingActionId) {
        return;
    }
    ClearPendingAction();
    ActionStatus = status;
    if (status == "" && Controller != none) {
        Controller.CloseAll(false, true);
    }
}

private function TrialActionTimedOut(GUIComponent sender)
{
    if (PendingActionId != 0) {
        ClearPendingAction();
        ActionStatus = "No response. Try again.";
    }
}

private function ClearPendingAction()
{
    if (PendingActionId != 0) {
        if (Client != none && Client.BriefingActionSerial == PendingActionId) {
            Client.OnBriefingActionResult = none;
        }
        KillTimer();
        PendingActionId = 0;
    }
}

private function bool OpenMedalTarget(GUIComponent sender)
{
    PlayerOwner().ConsoleCommand("ShowMedalTarget");
    return true;
}

private function bool OpenCollection(GUIComponent sender)
{
    PlayerOwner().ConsoleCommand(Eval(SelectedAchievementIndex >= 0, "ShowAchievements", "ShowTrophies"));
    return true;
}

private function bool IsWebURL(string url)
{
    url = Locs(url);
    return (Left(url, 8) == "https://" || Left(url, 7) == "http://")
        && InStr(url, " ") == -1 && InStr(url, Chr(34)) == -1
        && InStr(url, Chr(13)) == -1 && InStr(url, Chr(10)) == -1;
}

private function bool OpenServerLink(GUIComponent sender)
{
    if (Client != none && IsWebURL(Client.TrialBriefing.LinkURL)) {
        Controller.LaunchURL(Client.TrialBriefing.LinkURL);
        return true;
    }
    return false;
}

private function bool OpenWeeklyRecords(GUIComponent sender)
{
    local BTGUI_RankingsMenu rankings;

    if (Client == none || Client.TrialBriefing.WeeklyMap == "" || !Controller.OpenMenu(string(class'BTGUI_RankingsMenu'))) {
        return false;
    }

    rankings = BTGUI_RankingsMenu(Controller.ActivePage);
    if (rankings != none) {
        rankings.ShowMapRecords(Client.TrialBriefing.WeeklyMap);
    }
    return true;
}

#include classes/BTStringColorUtils.uci

defaultproperties
{
    PropagateVisibility=false
    OnPreDraw=RequestBriefing
    OnTimer=TrialActionTimedOut
    SelectedAchievementIndex=-1
    TrophyIcon=Texture'CompetitorTrophyIcon'

    Begin Object Class=BTGUI_SectionPanel Name=oRecapFrame
        WinLeft=0.568
        WinTop=0.01
        WinWidth=0.417
        WinHeight=0.205
        bBoundToParent=true
        bScaleToParent=true
        Caption="LIANDRI TRIAL BRIEFING"
        bUseGradient=false
        bDrawBody=true
    End Object
    RecapFrame=oRecapFrame

    Begin Object Class=GUIButton Name=oMedalTargetButton
        Caption="Find a Medal Target"
        StyleName="BTSecondaryButton"
        FontScale=FNS_Medium
        bBoundToParent=true
        bScaleToParent=true
        OnClick=OpenMedalTarget
    End Object
    MedalTargetButton=oMedalTargetButton

    Begin Object Class=BTGUI_OutlineActionIcon Name=oMedalTargetActionIcon
        ActionIcon=OAI_MedalTarget
    End Object
    MedalTargetActionIcon=oMedalTargetActionIcon

    Begin Object Class=BTGUI_SectionPanel Name=oServerFrame
        WinLeft=0.015
        WinTop=0.01
        WinWidth=0.54
        WinHeight=0.205
        bBoundToParent=true
        bScaleToParent=true
        Caption="SERVER BRIEFING"
        bUseGradient=false
        bDrawBody=true
    End Object
    ServerFrame=oServerFrame

    Begin Object Class=BTGUI_SectionPanel Name=oTrophyFrame
        WinLeft=0.015
        WinTop=0.425
        WinWidth=0.54
        WinHeight=0.56
        bBoundToParent=true
        bScaleToParent=true
        Caption="TODAY'S TROPHIES"
        bUseGradient=false
        bDrawBody=true
    End Object
    TrophyFrame=oTrophyFrame

    Begin Object Class=BTGUI_SectionPanel Name=oWeeklyFrame
        WinLeft=0.568
        WinTop=0.205
        WinWidth=0.417
        WinHeight=0.78
        bBoundToParent=true
        bScaleToParent=true
        Caption="TRIAL OF THE WEEK"
        bUseGradient=false
        bDrawBody=true
        bVisible=false
    End Object
    WeeklyFrame=oWeeklyFrame

    Begin Object Class=BTGUI_SectionPanel Name=oChallengeFrame
        WinLeft=0.568
        WinTop=0.695
        WinWidth=0.417
        WinHeight=0.29
        bBoundToParent=true
        bScaleToParent=true
        Caption="YOUR WEEKLY CHALLENGE"
        bUseGradient=false
        bDrawBody=true
        bVisible=false
    End Object
    ChallengeFrame=oChallengeFrame

    Begin Object Class=BTGUI_SectionPanel Name=oCurrentTrialFrame
        WinLeft=0.568
        WinTop=0.205
        WinWidth=0.417
        WinHeight=0.27
        bBoundToParent=true
        bScaleToParent=true
        Caption="CURRENT TRIAL"
        bUseGradient=false
        bDrawBody=true
        bVisible=false
    End Object
    CurrentTrialFrame=oCurrentTrialFrame

    Begin Object Class=GUIImage Name=oCurrentTrialPreview
        WinLeft=0.583
        WinTop=0.305
        WinWidth=0.387
        WinHeight=0.34
        bBoundToParent=true
        bScaleToParent=true
        ImageStyle=ISTY_Scaled
        ImageRenderStyle=MSTY_Normal
        bVisible=false
        RenderWeight=0.2
    End Object
    CurrentTrialPreview=oCurrentTrialPreview

    Begin Object Class=GUILabel Name=oCurrentTrialPreviewStatus
        WinLeft=0.583
        WinTop=0.305
        WinWidth=0.387
        WinHeight=0.34
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=218,G=231,B=244,A=255)
        FontScale=FNS_Small
        bVisible=false
        TextAlign=TXTA_Center
    End Object
    CurrentTrialPreviewStatus=oCurrentTrialPreviewStatus

    Begin Object Class=GUILabel Name=oTrialNameLabel
        WinLeft=0.583
        WinTop=0.255
        WinWidth=0.387
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=232,G=242,B=250,A=255)
        FontScale=FNS_Medium
        bVisible=false
    End Object
    TrialNameLabel=oTrialNameLabel

    Begin Object Class=GUILabel Name=oPersonalBestLabel
        WinLeft=0.583
        WinTop=0.305
        WinWidth=0.18
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=198,G=220,B=236,A=255)
        FontScale=FNS_Small
        Caption="Personal Best"
        bVisible=false
    End Object
    PersonalBestLabel=oPersonalBestLabel

    Begin Object Class=GUILabel Name=oPersonalBestTimeLabel
        WinLeft=0.773
        WinTop=0.305
        WinWidth=0.197
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=255,G=205,B=50,A=255)
        FontScale=FNS_Medium
        TextAlign=TXTA_Right
        bVisible=false
    End Object
    PersonalBestTimeLabel=oPersonalBestTimeLabel

    Begin Object Class=BTGUI_MedalStack Name=oEarnedMedalStack
        WinLeft=0.773
        WinTop=0.305
        WinWidth=0.105
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        bVisible=false
    End Object
    EarnedMedalStack=oEarnedMedalStack

    Begin Object Class=GUILabel Name=oTrialRankLabel
        WinLeft=0.583
        WinTop=0.355
        WinWidth=0.18
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=163,G=190,B=210,A=255)
        FontScale=FNS_Small
        bVisible=false
    End Object
    TrialRankLabel=oTrialRankLabel

    Begin Object Class=GUILabel Name=oMedalProgressLabel
        WinLeft=0.773
        WinTop=0.355
        WinWidth=0.197
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=163,G=190,B=210,A=255)
        FontScale=FNS_Small
        TextAlign=TXTA_Right
        bVisible=false
    End Object
    MedalProgressLabel=oMedalProgressLabel

    Begin Object Class=BTGUI_MedalStack Name=oTargetMedalStack
        WinLeft=0.93
        WinTop=0.355
        WinWidth=0.04
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        bVisible=false
    End Object
    TargetMedalStack=oTargetMedalStack

    Begin Object Class=GUILabel Name=oWelcomeLabel
        WinLeft=0.586
        WinTop=0.055
        WinWidth=0.385
        WinHeight=0.04
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=232,G=242,B=250,A=255)
    End Object
    WelcomeLabel=oWelcomeLabel

    Begin Object Class=GUIImage Name=oRecapMetrics
        bScaleToParent=true
        bBoundToParent=true
        bAcceptsInput=false
        RenderWeight=0.40
        OnDraw=DrawRecapMetrics
    End Object
    RecapMetrics=oRecapMetrics

    Begin Object Class=BTGUI_StatCard Name=oRankRecapCard
    End Object
    RankRecapCard=oRankRecapCard

    Begin Object Class=BTGUI_StatCard Name=oRatingRecapCard
    End Object
    RatingRecapCard=oRatingRecapCard

    Begin Object Class=BTGUI_StatCard Name=oMedalsRecapCard
    End Object
    MedalsRecapCard=oMedalsRecapCard

    Begin Object Class=GUIScrollTextBox Name=oRecapText
        WinLeft=0.586
        WinTop=0.102
        WinWidth=0.385
        WinHeight=0.075
        bBoundToParent=true
        bScaleToParent=true
        bNoTeletype=true
        StyleName="NoBackground"
        FontScale=FNS_Small
    End Object
    RecapText=oRecapText

    Begin Object Class=GUIScrollTextBox Name=oServerText
        WinLeft=0.028
        WinTop=0.277
        WinWidth=0.514
        WinHeight=0.074
        bBoundToParent=true
        bScaleToParent=true
        bNoTeletype=true
        StyleName="NoBackground"
        FontScale=FNS_Small
    End Object
    ServerText=oServerText

    Begin Object Class=GUIButton Name=oLinkButton
        WinLeft=0.028
        WinTop=0.355
        WinWidth=0.23
        WinHeight=0.044
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        CaptionAlign=TXTA_Center
        bAutoShrink=false
        Caption="Server Link"
        OnClick=OpenServerLink
    End Object
    LinkButton=oLinkButton

    Begin Object Class=BTGUI_BriefingItemsListBox Name=oTrophyList
        WinLeft=0.028
        WinTop=0.477
        WinWidth=0.514
        WinHeight=0.38
        bBoundToParent=true
        bScaleToParent=true
    End Object
    TrophyList=oTrophyList

    Begin Object Class=GUIButton Name=oTrophyActionButton
        WinLeft=0.402
        WinTop=0.878
        WinWidth=0.128
        WinHeight=0.036
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=true
        bVisible=false
        OnClick=PlayTrial
    End Object
    TrophyActionButton=oTrophyActionButton

    Begin Object Class=GUILabel Name=oTrophyActionFeedback
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=163,G=190,B=210,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        bMultiLine=true
        VertAlign=TXTA_Center
        bVisible=false
    End Object
    TrophyActionFeedback=oTrophyActionFeedback

    Begin Object Class=GUIButton Name=oCollectionButton
        WinLeft=0.402
        WinTop=0.921
        WinWidth=0.128
        WinHeight=0.036
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        Caption="My Trophies"
        Hint="Open your trophy collection."
        OnClick=OpenCollection
    End Object
    CollectionButton=oCollectionButton

    Begin Object Class=GUIImage Name=oWeeklyPreview
        WinLeft=0.582
        WinTop=0.278
        WinWidth=0.389
        WinHeight=0.255
        bBoundToParent=true
        bScaleToParent=true
        ImageStyle=ISTY_Scaled
        ImageRenderStyle=MSTY_Normal
        bVisible=false
    End Object
    WeeklyPreview=oWeeklyPreview

    Begin Object Class=GUILabel Name=oPreviewStatus
        WinLeft=0.582
        WinTop=0.382
        WinWidth=0.389
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=218,G=231,B=244,A=255)
        FontScale=FNS_Small
        bVisible=false
        TextAlign=TXTA_Center
        Caption="No screenshot available"
    End Object
    PreviewStatus=oPreviewStatus

    Begin Object Class=GUILabel Name=oWeeklyTitle
        WinLeft=0.582
        WinTop=0.545
        WinWidth=0.389
        WinHeight=0.055
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=218,G=231,B=244,A=255)
        FontScale=FNS_Medium
        bVisible=false
    End Object
    WeeklyTitle=oWeeklyTitle

    Begin Object Class=GUILabel Name=oWeeklyAuthor
        WinLeft=0.582
        WinTop=0.608
        WinWidth=0.389
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=218,G=231,B=244,A=255)
        FontScale=FNS_Small
        bVisible=false
    End Object
    WeeklyAuthor=oWeeklyAuthor

    Begin Object Class=GUILabel Name=oWeeklyPersonalBest
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=232,G=242,B=250,A=255)
        FontScale=FNS_Small
        bVisible=false
    End Object
    WeeklyPersonalBest=oWeeklyPersonalBest

    Begin Object Class=GUILabel Name=oWeeklyRank
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=163,G=190,B=210,A=255)
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        bVisible=false
    End Object
    WeeklyRank=oWeeklyRank

    Begin Object Class=GUILabel Name=oWeeklyTarget
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=250,G=213,B=131,A=255)
        FontScale=FNS_Small
        bVisible=false
    End Object
    WeeklyTarget=oWeeklyTarget

    Begin Object Class=GUILabel Name=oWeeklyActionFeedback
        bBoundToParent=true
        bScaleToParent=true
        TextColor=(R=163,G=190,B=210,A=255)
        FontScale=FNS_Small
        bMultiLine=true
        VertAlign=TXTA_Center
        bVisible=false
    End Object
    WeeklyActionFeedback=oWeeklyActionFeedback

    Begin Object Class=GUIButton Name=oWeeklyActionButton
        WinLeft=0.582
        WinTop=0.919
        WinWidth=0.185
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        Caption="Unavailable"
        bVisible=false
        OnClick=PlayTrial
    End Object
    WeeklyActionButton=oWeeklyActionButton

    Begin Object Class=GUIButton Name=oWeeklyRecordsButton
        WinLeft=0.783
        WinTop=0.919
        WinWidth=0.188
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        Caption="View Records"
        bVisible=false
        OnClick=OpenWeeklyRecords
    End Object
    WeeklyRecordsButton=oWeeklyRecordsButton

    Begin Object Class=GUIButton Name=oCurrentTrialPlayButton
        WinLeft=0.79
        WinTop=0.914
        WinWidth=0.186
        WinHeight=0.061
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        CaptionAlign=TXTA_Center
        bAutoShrink=false
        RenderWeight=0.4
        bVisible=false
        Caption=""
        OnClick=PlayCurrentTrial
    End Object
    CurrentTrialPlayButton=oCurrentTrialPlayButton

    Begin Object Class=GUILabel Name=oCurrentTrialPlayLabel
        WinLeft=0.79
        WinTop=0.914
        WinWidth=0.186
        WinHeight=0.061
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTPrimaryButton"
        FontScale=FNS_Medium
        TextAlign=TXTA_Center
        VertAlign=TXTA_Center
        bMultiLine=true
        bAcceptsInput=false
        bVisible=false
        RenderWeight=0.41
    End Object
    CurrentTrialPlayLabel=oCurrentTrialPlayLabel

    Begin Object Class=BTGUI_PersonalGhostToggle Name=oCurrentTrialRaceCheck
        WinWidth=0.0
        WinHeight=0.0
        RenderWeight=0.4
        bVisible=false
    End Object
    CurrentTrialRaceCheck=oCurrentTrialRaceCheck

}
