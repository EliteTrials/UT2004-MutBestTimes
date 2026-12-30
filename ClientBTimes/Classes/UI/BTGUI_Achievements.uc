//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_Achievements extends BTGUI_StatsTab
    dependson(BTClient_ClientReplication);

var() const Texture TileMat;

var automated BTGUI_CategoryTreeListBox CategoriesListBox;
var automated BTGUI_SectionPanel AchievementsBackground, CategoriesBackground;
var automated GUIVertImageListBox   AchievementsListBox;
var automated GUIEditBox SearchBox;
var automated BTGUI_ComboBox StatusFilter;
var automated BTGUI_PersonalTitlePicker TitlePicker;
var automated GUIImage SummaryPanel;
var automated GUIImage SummaryRecentPanel, SummaryProgressPanel;
var automated GUIImage AccoladePointsPanel;
var automated GUIButton ResetFiltersButton, RecentPreviousButton, RecentNextButton;

var private bool bWaitingForCategories, bWaitingForResponse;
var private bool bShowingSummary;
var private string CurrentCategoryId, LastRecentAchievementTitle;
var private int RecentAchievementPage, LastRecentAchievementCount, HoveredAchievementItem;
var private float AchievementHoverStartedAt;

const SummaryCategoryId = "__ACCOLADE_SUMMARY__";

function InitComponent( GUIController InController, GUIComponent InOwner )
{
    super.InitComponent( InController, InOwner );
    AchievementsListBox.List.OnDrawItem = InternalOnDrawItem;
    AchievementsListBox.List.OnPreDraw = InternalOnAchievementsPreDraw;
    AchievementsListBox.List.bDrawSelectionBorder = false;
    HoveredAchievementItem = -1;
    AchievementsListBox.List.OnChange = InternalOnAchievementSelected;
    AchievementsListBox.List.OnClick = OnPingListClick;
    AchievementsListBox.List.OnRightClick = InternalOnAchievementRightClick;
    AchievementsListBox.ContextMenu.OnOpen = InternalOnAchievementContextOpen;
    AchievementsListBox.ContextMenu.OnSelect = InternalOnAchievementContextSelect;
    CategoriesListBox.List.OnChange = InternalOnCategorySelectionChanged;
    CategoriesListBox.ResolveCategoryIcon = GetCategoryIcon;
    SearchBox.OnChange = InternalOnFilterChanged;

    StatusFilter.OnChange = none;
    StatusFilter.AddItem("All");
    StatusFilter.AddItem("Completed");
    StatusFilter.AddItem("In Progress");
    StatusFilter.AddItem("Not Started");
    StatusFilter.SetText("All");
    StatusFilter.OnChange = InternalOnFilterChanged;
    SetSummaryView(false);
}

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if (bShow) {
        // TabPanel visibility propagation shows every child; restore the active view's visibility.
        SetSummaryView(bShowingSummary);
    }
    TitlePicker.SetClient(CRI);

    if( !bShow || CRI == none )
    {
        return;
    }

    CRI.OnAchievementCategoryReceived = InternalOnAchievementCategoryReceived;
    CRI.OnAchievementCategoriesCompleted = InternalOnAchievementCategoriesCompleted;
    CRI.OnAchievementStateReceived = InternalOnAchievementStateReceived;
    CRI.OnAchievementStatesCompleted = InternalOnAchievementStatesCompleted;
    RebuildCategoriesList();

    if( CRI.AchievementCategories.Length == 0 && !bWaitingForCategories )
    {
        bWaitingForCategories = true;
        CRI.ServerRequestAchievementCategories();
    }
    else if( CurrentCategoryId == "" )
    {
        SelectInitialCategory();
    }
}

event Free()
{
    if( CRI != none )
    {
        CRI.OnAchievementCategoryReceived = none;
        CRI.OnAchievementCategoriesCompleted = none;
        CRI.OnAchievementStateReceived = none;
        CRI.OnAchievementStatesCompleted = none;
    }

    super.Free();
}

function InternalOnAchievementCategoryReceived( int index )
{
    local BTClient_ClientReplication.sAchievementCategory cat;
    local int parentIndex;
    local int i;

    if( CRI == none || index < 0 || index >= CRI.AchievementCategories.Length )
    {
        return;
    }

    cat = CRI.AchievementCategories[index];
    if( cat.ParentId != "" )
    {
        parentIndex = -1;
        for( i = 0; i < CRI.AchievementCategories.Length; ++ i )
        {
            if( CRI.AchievementCategories[i].Id ~= cat.ParentId )
            {
                parentIndex = i;
                break;
            }
        }

        if( parentIndex != -1 )
        {
            CategoriesListBox.List.AddItem(
                "   "$cat.Name,
                cat.ID,
                "   "$CRI.AchievementCategories[parentIndex].Name,
                true
            );
        }
    }
    else
    {
        CategoriesListBox.List.AddItem( "   "$cat.Name, cat.ID,, true );
    }
}

function InternalOnAchievementCategoriesCompleted()
{
    bWaitingForCategories = false;
    RebuildCategoriesList();
    SelectInitialCategory();
}

private function RebuildCategoriesList()
{
    local int i;

    if( CRI == none || CategoriesListBox.List.Elements.Length > 0 )
    {
        return;
    }

    CategoriesListBox.List.AddItem("   Summary", SummaryCategoryId,, true);
    for( i = 0; i < CRI.AchievementCategories.Length; ++ i )
    {
        InternalOnAchievementCategoryReceived(i);
    }
}

private function SelectInitialCategory()
{
    local int i, listIndex;

    if( CRI == none || CurrentCategoryId != "" )
    {
        return;
    }

    listIndex = CategoriesListBox.List.FindIndexByValue(SummaryCategoryId, true);
    if (listIndex != -1) {
        CategoriesListBox.List.SetIndex(listIndex);
        InternalOnCategoryClicked(CategoriesListBox);
        return;
    }

    for( i = 0; i < CRI.AchievementCategories.Length; ++ i )
    {
        if( CRI.AchievementCategories[i].ParentId != "" )
        {
            listIndex = CategoriesListBox.List.FindIndexByValue(CRI.AchievementCategories[i].Id, true);
            if( listIndex != -1 )
            {
                CategoriesListBox.List.SetIndex(listIndex);
                InternalOnCategoryClicked(CategoriesListBox);
                return;
            }
        }
    }

    if( CRI.AchievementCategories.Length > 0 )
    {
        listIndex = CategoriesListBox.List.FindIndexByValue(CRI.AchievementCategories[0].Id, true);
        if( listIndex != -1 )
        {
            CategoriesListBox.List.SetIndex(listIndex);
            InternalOnCategoryClicked(CategoriesListBox);
        }
    }
}

function bool InternalOnCategoryClicked( GUIComponent sender )
{
    local string val;

    if( CRI == none )
    {
        return true;
    }

    val = CategoriesListBox.List.GetValue();

    if (bWaitingForResponse) {
        return true;
    }

    if (val ~= SummaryCategoryId) {
        if (bShowingSummary) {
            return true;
        }

        CurrentCategoryId = "";
        RecentAchievementPage = 0;
        bShowingSummary = true;
        SetSummaryView(true);
        AchievementsBackground.Caption = "SUMMARY";
        CRI.RequestAchievementSummary();
        return true;
    }

    if (val == "") {
        return true;
    }

    bShowingSummary = false;
    SetSummaryView(false);
    if (val ~= CurrentCategoryId) {
        return true;
    }

    RequestCategoryAchievements(val);
    return true;
}

private function InternalOnCategorySelectionChanged(GUIComponent sender)
{
    InternalOnCategoryClicked(sender);
}

private function RequestCategoryAchievements(string categoryId)
{
    if (CRI == none || categoryId == "") {
        return;
    }

    CurrentCategoryId = categoryId;
    AchievementsBackground.Caption = GetCategoryName(categoryId);
    AchievementsListBox.List.Clear();
    CRI.AchievementsStates.Length = 0;

    bWaitingForResponse = true;
    CRI.OnAchievementStateReceived = InternalOnAchievementStateReceived;
    CRI.OnAchievementStatesCompleted = InternalOnAchievementStatesCompleted;
    CRI.ServerRequestAchievementsByCategory(categoryId);
}

function InternalOnAchievementStateReceived( int index )
{
    local BTClient_ClientReplication.sAchievementState achievement;

    if( CRI == none || index < 0 || index >= CRI.AchievementsStates.Length )
    {
        return;
    }

    achievement = CRI.AchievementsStates[index];
    if( MatchesAchievementFilters( achievement ) )
    {
        AchievementsListBox.List.Add(GetAchievementIcon(index), index);
    }
}

function InternalOnAchievementStatesCompleted( string categoryId )
{
    if( categoryId ~= CurrentCategoryId )
    {
        bWaitingForResponse = false;
        RebuildAchievementsList();
        if (!(CategoriesListBox.List.GetValue() ~= CurrentCategoryId)) {
            InternalOnCategoryClicked(CategoriesListBox);
        }
    }
}

function InternalOnFilterChanged( GUIComponent sender )
{
    RebuildAchievementsList();
}

function bool InternalOnResetFilters(GUIComponent sender)
{
    SearchBox.SetText("");
    StatusFilter.SetText("All");
    RebuildAchievementsList();

    return true;
}

function bool InternalOnAchievementsPreDraw(Canvas C)
{
    local GUIVertImageList list;
    local int hoverPosition, hoveredItem;

    // Keep cards readable on smaller screens without stretching tall cards.
    AchievementsListBox.List.NoVisibleRows = Clamp(int(AchievementsListBox.List.ActualHeight()/152), 1, 3);

    list = AchievementsListBox.List;
    hoveredItem = -1;
    if (list.IsInClientBounds() && list.ItemsPerPage > 0) {
        hoverPosition = list.CalculateIndex(true);
        if (hoverPosition >= 0 && hoverPosition < list.Elements.Length) {
            hoveredItem = list.Elements[hoverPosition].Item;
        }
    }
    if (hoveredItem != HoveredAchievementItem) {
        HoveredAchievementItem = hoveredItem;
        AchievementHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }

    return false;
}

function InternalOnAchievementSelected(GUIComponent sender)
{
    local int index;

    index = AchievementsListBox.List.GetItem();
    if (CRI != none && index >= 0 && index < CRI.AchievementsStates.Length) {
        AchievementsListBox.SetHint(CRI.AchievementsStates[index].Title $ ": "
            $ CRI.AchievementsStates[index].Description
            $ Eval(CRI.AchievementsStates[index].bEarned && CRI.AchievementsStates[index].bCanUseAsTitle,
                " Right-click to manage your personal title.", ""));
    }
}

private function bool InternalOnAchievementRightClick(GUIComponent sender)
{
    return false;
}

private function bool InternalOnAchievementContextOpen(GUIContextMenu sender)
{
    local int index;

    index = AchievementsListBox.List.GetItem();
    if (CRI == none || index < 0 || index >= CRI.AchievementsStates.Length) {
        return false;
    }

    sender.ContextItems.Length = 0;
    if (!CRI.AchievementsStates[index].bEarned) {
        sender.AddItem("Ping in Chat");
        return true;
    }
    if (CRI.Title ~= CRI.AchievementsStates[index].Title) {
        sender.AddItem("Remove Personal Title");
    } else {
        if (CRI.AchievementsStates[index].bCanUseAsTitle) {
            sender.AddItem("Use as Personal Title");
        }
        if (CRI.Title != "") {
            sender.AddItem("Clear Personal Title");
        }
    }

    sender.AddItem("Ping in Chat");
    return true;
}

private function InternalOnAchievementContextSelect(GUIContextMenu sender, int clickIndex)
{
    local int index;

    if (clickIndex >= 0 && clickIndex < sender.ContextItems.Length && sender.ContextItems[clickIndex] == "Ping in Chat") {
        PingSelection(AchievementsListBox.List);
        return;
    }
    index = AchievementsListBox.List.GetItem();
    if (CRI == none || index < 0 || index >= CRI.AchievementsStates.Length
        || !CRI.AchievementsStates[index].bEarned) {
        return;
    }

    if (clickIndex == 0) {
        if (CRI.Title ~= CRI.AchievementsStates[index].Title) {
            CRI.ServerSetPersonalTitle("");
        } else if (CRI.AchievementsStates[index].bCanUseAsTitle) {
            CRI.ServerSetPersonalTitle(CRI.AchievementsStates[index].Title);
        } else {
            return;
        }
    } else if (clickIndex == 1 && CRI.Title != "") {
        CRI.ServerSetPersonalTitle("");
    }
}

private function bool MatchesAchievementFilters( BTClient_ClientReplication.sAchievementState achievement )
{
    local string searchText, filterText, searchableText;

    searchText = Caps(SearchBox.GetText());
    if( searchText != "" )
    {
        searchableText = Caps(achievement.Title $ " " $ achievement.Description);
        if( InStr(searchableText, searchText) == -1 )
        {
            return false;
        }
    }

    filterText = StatusFilter.GetText();
    if( filterText ~= "Completed" )
    {
        return achievement.bEarned;
    }
    if( filterText ~= "In Progress" )
    {
        return !achievement.bEarned && achievement.Count > 0 && achievement.Progress > 0;
    }
    if( filterText ~= "Not Started" )
    {
        return !achievement.bEarned && achievement.Progress <= 0;
    }

    return true;
}

private function RebuildAchievementsList()
{
    local int i;
    local BTClient_ClientReplication.sAchievementState achievement;

    if( CRI == none )
    {
        return;
    }

    AchievementsListBox.List.Clear();
    for( i = 0; i < CRI.AchievementsStates.Length; ++ i )
    {
        achievement = CRI.AchievementsStates[i];
        if( MatchesAchievementFilters( achievement ) )
        {
            AchievementsListBox.List.Add(GetAchievementIcon(i), i);
        }
    }
}

private function SetSummaryView(bool bShowSummary)
{
    SearchBox.SetVisibility(!bShowSummary);
    StatusFilter.SetVisibility(!bShowSummary);
    ResetFiltersButton.SetVisibility(!bShowSummary);
    SummaryPanel.SetVisibility(!bShowSummary);
    AchievementsListBox.SetVisibility(!bShowSummary);
    SummaryRecentPanel.SetVisibility(bShowSummary);
    RecentPreviousButton.SetVisibility(bShowSummary && RecentAchievementPage > 0);
    RecentNextButton.SetVisibility(bShowSummary && CRI != none && (RecentAchievementPage + 1) * 4 < CRI.RecentAchievements.Length);
    SummaryProgressPanel.SetVisibility(bShowSummary);
}

function bool InternalOnPreviousRecentPage(GUIComponent sender)
{
    if (RecentAchievementPage > 0) {
        --RecentAchievementPage;
    }

    return true;
}

function bool InternalOnNextRecentPage(GUIComponent sender)
{
    if (CRI != none && (RecentAchievementPage + 1) * 4 < CRI.RecentAchievements.Length) {
        ++RecentAchievementPage;
    }

    return true;
}

function bool InternalOnDrawRecentSummary(Canvas C)
{
    local int i, totalCount, visibleCount, firstIndex, achievementIndex, pageCount, column, row;
    local float width, height, cardWidth, cardHeight, cardX, cardY, iconSize;
    local float textX, textWidth, textHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local Material icon;
    local string pointsText, pageText;

    if (!bShowingSummary) {
        return true;
    }

    width = SummaryRecentPanel.ActualWidth();
    height = SummaryRecentPanel.ActualHeight();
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

    C.SetOrigin(SummaryRecentPanel.ActualLeft(), SummaryRecentPanel.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.DrawColor = #0x071C30F5;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = #0x24658CFF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 2, 0, 0, 1, 1);
    C.DrawColor = #0xF2F6FCFF;
    C.SetPos(12, 9);
    C.DrawTextClipped("RECENT ACCOLADES");
    C.DrawColor = #0x91A9BCFF;
    C.SetPos(12, 27);
    C.DrawTextClipped("Recently unlocked this session");

    totalCount = 0;
    if (CRI != none) {
        totalCount = CRI.RecentAchievements.Length;
        if (totalCount > 0 && (LastRecentAchievementCount != totalCount || LastRecentAchievementTitle != CRI.RecentAchievements[0].Title)) {
            LastRecentAchievementTitle = CRI.RecentAchievements[0].Title;
            LastRecentAchievementCount = totalCount;
            RecentAchievementPage = 0;
        }
    }

    pageCount = Max(1, Ceil(float(totalCount) / 4.0));
    RecentAchievementPage = Clamp(RecentAchievementPage, 0, pageCount - 1);
    firstIndex = RecentAchievementPage * 4;
    visibleCount = Min(4, totalCount - firstIndex);
    RecentPreviousButton.SetVisibility(CRI != none && RecentAchievementPage > 0);
    RecentNextButton.SetVisibility(CRI != none && firstIndex + visibleCount < totalCount);

    if (totalCount > 4) {
        pageText = string(firstIndex + 1) $ "-" $ string(firstIndex + visibleCount) @ "/" @ string(totalCount);
        C.StrLen(pageText, textWidth, textHeight);
        C.DrawColor = #0x91A9BCFF;
        C.SetPos(width - textWidth - 82, 28);
        C.DrawTextClipped(pageText);
    }

    if (totalCount == 0) {
        C.DrawColor = #0xB7C7D5FF;
        C.SetPos(16, 61);
        if (CRI.bAchievementSummaryPending) {
            C.DrawTextClipped("Loading accolade history...");
        } else {
            C.DrawTextClipped("No accolades earned this session yet.");
        }
    } else {
        cardWidth = (width - 36) * 0.5;
        cardHeight = FMax(1, (height - 62) * 0.5);
        for (i = 0; i < visibleCount; ++i) {
            achievementIndex = firstIndex + i;
            column = i % 2;
            row = i / 2;
            cardX = 12 + column * (cardWidth + 8);
            cardY = 48 + row * (cardHeight + 6);
            C.DrawColor = #0x0B2740E8;
            C.SetPos(cardX, cardY);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth, cardHeight, 0, 0, 1, 1);

            C.DrawColor = CRI.RecentAchievements[achievementIndex].EffectColor;
            C.Style = 5;
            C.SetPos(cardX, cardY);
            C.DrawTileClipped(Shader'Achievement_Effect', cardWidth, cardHeight, 0, 0, 110, 128);
            C.Style = 1;

            icon = Material(DynamicLoadObject(CRI.RecentAchievements[achievementIndex].Icon, class'Material', true));
            if (icon == none) {
                icon = class'BTClient_Resources'.default.AccoladePointsIcon;
            }
            iconSize = FMin(48, cardHeight - 14);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.Style = 5;
            C.SetPos(cardX + 8, cardY + (cardHeight - iconSize) * 0.5);
            C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
            C.Style = 1;

            textX = cardX + iconSize + 22;
            textWidth = cardWidth - iconSize - 32;
            C.DrawColor = #0xF4F7FAFF;
            DrawAchievementText(C, CRI.RecentAchievements[achievementIndex].Title, textX, cardY + 9, textWidth, 2, true);
            pointsText = "+" $ string(CRI.RecentAchievements[achievementIndex].Points) @ "pts";
            C.StrLen(pointsText, textWidth, textHeight);
            C.DrawColor = #0xFFD45CFF;
            C.SetPos(cardX + cardWidth - textWidth - 10, cardY + cardHeight - textHeight - 7);
            C.DrawTextClipped(pointsText);

            C.DrawColor = #0x2C8F72FF;
            C.SetPos(cardX, cardY);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth, 1, 0, 0, 1, 1);
            C.SetPos(cardX, cardY + cardHeight - 1);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', cardWidth, 1, 0, 0, 1, 1);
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

function bool InternalOnDrawProgressSummary(Canvas C)
{
    local int i, column, row, rowCount, totalCount, completedCount, totalPoints, earnedPoints;
    local float width, height, progressRatio, cellWidth, cellHeight, cellX, cellY, iconSize;
    local float textWidth, textHeight, labelWidth, maxRows;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local Material icon;
    local string progressText;

    if (!bShowingSummary) {
        return true;
    }

    if (CRI == none) {
        return true;
    }
    CRI.RequestAchievementSummary();

    width = SummaryProgressPanel.ActualWidth();
    height = SummaryProgressPanel.ActualHeight();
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

    C.SetOrigin(SummaryProgressPanel.ActualLeft(), SummaryProgressPanel.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.DrawColor = #0x071C30F5;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = #0x24658CFF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 2, 0, 0, 1, 1);

    for (i = 0; i < CRI.AchievementSummary.Length; ++i) {
        totalCount += CRI.AchievementSummary[i].Total;
        completedCount += CRI.AchievementSummary[i].Completed;
        totalPoints += CRI.AchievementSummary[i].TotalPoints;
        earnedPoints += CRI.AchievementSummary[i].EarnedPoints;
    }
    if (totalCount > 0) {
        progressRatio = float(completedCount) / float(totalCount);
    }

    C.DrawColor = #0xF2F6FCFF;
    C.SetPos(12, 9);
    C.DrawTextClipped("PROGRESS OVERVIEW");
    C.DrawColor = #0xB7C7D5FF;
    C.SetPos(12, 29);
    if (totalCount > 0) {
        C.DrawTextClipped(string(completedCount) @ "/" @ string(totalCount) @ "accolades completed");
        progressText = string(earnedPoints) @ "/" @ string(totalPoints) @ "points earned";
    } else if (CRI.bAchievementSummaryPending) {
        C.DrawTextClipped("Calculating accolade progress...");
        progressText = "";
    } else {
        C.DrawTextClipped("No accolade progress available.");
        progressText = "";
    }

    if (totalCount > 0) {
        C.StrLen(progressText, textWidth, textHeight);
        C.DrawColor = #0xFFD45CFF;
        C.SetPos(width - textWidth - 12, 29);
        C.DrawTextClipped(progressText);
        C.DrawColor = #0x183950FF;
        C.SetPos(12, 49);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width - 24, 6, 0, 0, 1, 1);
        C.DrawColor = #0x2CCB90FF;
        C.SetPos(12, 49);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', (width - 24) * progressRatio, 6, 0, 0, 1, 1);
    }

    rowCount = (CRI.AchievementSummary.Length + 1) / 2;
    if (rowCount > 0) {
        maxRows = Min(rowCount, 6);
        cellHeight = (height - 72) / maxRows;
        cellWidth = (width - 36) * 0.5;
        for (i = 0; i < CRI.AchievementSummary.Length && i < maxRows * 2; ++i) {
            column = i % 2;
            row = i / 2;
            cellX = 12 + column * (cellWidth + 8);
            cellY = 66 + row * cellHeight;
            C.DrawColor = #0x0B2740D8;
            C.SetPos(cellX, cellY);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', cellWidth, cellHeight - 4, 0, 0, 1, 1);

            icon = GetCategoryIcon(CRI.AchievementSummary[i].CategoryId);
            if (icon == none) {
                icon = Texture'AchievementCategoryDefault';
            }
            iconSize = FMin(18, cellHeight - 16);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.Style = 5;
            C.SetPos(cellX + 7, cellY + 5);
            C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
            C.Style = 1;

            progressText = string(CRI.AchievementSummary[i].Completed) $ "/" $ string(CRI.AchievementSummary[i].Total);
            C.StrLen(progressText, textWidth, textHeight);
            labelWidth = cellWidth - iconSize - textWidth - 32;
            C.DrawColor = #0xF2F6FCFF;
            C.SetPos(cellX + iconSize + 14, cellY + 5);
            C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, GetCategoryName(CRI.AchievementSummary[i].CategoryId), labelWidth));
            C.DrawColor = #0xB7C7D5FF;
            C.SetPos(cellX + cellWidth - textWidth - 8, cellY + 5);
            C.DrawTextClipped(progressText);

            C.DrawColor = #0x183950FF;
            C.SetPos(cellX + 8, cellY + cellHeight - 14);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', cellWidth - 16, 4, 0, 0, 1, 1);
            if (CRI.AchievementSummary[i].Total > 0) {
                progressRatio = float(CRI.AchievementSummary[i].Completed) / float(CRI.AchievementSummary[i].Total);
                C.DrawColor = #0x2CCB90FF;
                C.SetPos(cellX + 8, cellY + cellHeight - 14);
                C.DrawTileClipped(Texture'Engine.WhiteTexture', (cellWidth - 16) * progressRatio, 4, 0, 0, 1, 1);
            }
        }
    }

    // Draw the recent panel from the active summary renderer so its cards are
    // not covered by adjacent summary controls or the achievement list.
    InternalOnDrawRecentSummary(C);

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

private function Material GetAchievementIcon( int index )
{
    local Material icon;

    if( CRI != none && index >= 0 && index < CRI.AchievementsStates.Length && CRI.AchievementsStates[index].Icon != "" )
    {
        icon = Material(DynamicLoadObject(CRI.AchievementsStates[index].Icon, class'Material', true));
    }

    if( icon == none )
    {
        icon = GetCategoryIcon(CurrentCategoryId);
    }

    if( icon == none )
    {
        icon = class'BTUI_AchievementState'.default.AchievementDefaultIcon;
    }

    return icon;
}

private function Material GetCategoryIcon(string categoryId)
{
    local int i;
    local string iconName;

    if (categoryId ~= SummaryCategoryId) {
        return class'BTClient_Resources'.default.AccoladePointsIcon;
    }

    if( CRI != none )
    {
        for( i = 0; i < CRI.AchievementCategories.Length; ++ i )
        {
            if( CRI.AchievementCategories[i].Id ~= categoryId )
            {
                iconName = CRI.AchievementCategories[i].Icon;
                break;
            }
        }
    }

    if( iconName != "" )
    {
        return Material(DynamicLoadObject(iconName, class'Material', true));
    }

    return Texture'AchievementCategoryDefault';
}

private function string GetCategoryName(string categoryId)
{
    local int i;

    if( CRI != none )
    {
        for( i = 0; i < CRI.AchievementCategories.Length; ++ i )
        {
            if( CRI.AchievementCategories[i].Id ~= categoryId )
            {
                return CRI.AchievementCategories[i].Name;
            }
        }
    }

    return CategoriesListBox.List.GetCaption();
}

final static preoperator Color #( int rgbInt )
{
    local Color c;

    c.R = rgbInt >> 24;
    c.G = rgbInt >> 16;
    c.B = rgbInt >> 8;
    c.A = (rgbInt & 255);
    return c;
}

private static final function float DrawAchievementText(
    Canvas C,
    string text,
    float X,
    float Y,
    float width,
    int maxLines,
    optional bool bBold)
{
    local array<string> lines;
    local int i, lineCount;
    local float textWidth, textHeight, layoutWidth;

    if (width <= 0 || maxLines <= 0 || text == "") {
        return 0;
    }

    layoutWidth = width;
    if (bBold) {
        layoutWidth -= 1;
    }

    C.StrLen("T", textWidth, textHeight);
    C.WrapStringToArray(text, lines, layoutWidth);
    lineCount = Min(lines.Length, maxLines);
    for (i = 0; i < lineCount; ++i) {
        if (i == lineCount - 1 && lines.Length > maxLines) {
            lines[i] = class'BTStaticUtils'.static.FitMessageText(C, lines[i], layoutWidth, true);
        }
        if (bBold) {
            C.SetPos(X + 1, Y + i*(textHeight + 3));
            C.DrawTextClipped(lines[i]);
        }
        C.SetPos(X, Y + i*(textHeight + 3));
        C.DrawTextClipped(lines[i]);
    }

    return lineCount*(textHeight + 3);
}

function bool InternalOnDrawSummary(Canvas C)
{
    local int i, totalCount, completedCount, totalPoints, earnedPoints;
    local float width, height, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local float progressRatio, textWidth, textHeight, textTop;
    local string categorySummary;

    if (CRI == none || bShowingSummary) {
        return true;
    }

    width = SummaryPanel.ActualWidth();
    height = SummaryPanel.ActualHeight();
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

    C.SetOrigin(SummaryPanel.ActualLeft(), SummaryPanel.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.DrawColor = #0x071C30FF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    if (bWaitingForCategories) {
        categorySummary = "Loading accolade categories...";
    } else if (bWaitingForResponse) {
        categorySummary = "Loading accolades...";
    } else if (CRI.AchievementsStates.Length == 0) {
        if (CurrentCategoryId == "") {
            categorySummary = "Select a category to view its accolades.";
        } else {
            categorySummary = "No accolades in this category.";
        }
    } else {
        totalCount = CRI.AchievementsStates.Length;
        for (i = 0; i < totalCount; ++i) {
            totalPoints += Max(CRI.AchievementsStates[i].Points, 0);
            if (CRI.AchievementsStates[i].bEarned) {
                ++completedCount;
                earnedPoints += Max(CRI.AchievementsStates[i].Points, 0);
            }
        }

        progressRatio = float(completedCount)/float(totalCount);
        categorySummary = string(completedCount) $ " / " $ string(totalCount) $ " completed | "
            $ string(earnedPoints) $ " / " $ string(totalPoints) $ " category points";
        if (AchievementsListBox.List.Elements.Length == 0) {
            categorySummary = "No matching accolades";
        }
    }

    C.StrLen(categorySummary, textWidth, textHeight);
    textTop = FMax(2, FMin(10, height - textHeight - 12));
    C.DrawColor = #0xEDF3F9FF;
    C.SetPos(12, textTop);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, categorySummary, width - 24));

    if (totalCount > 0 && height >= textHeight + 12) {
        C.DrawColor = #0x183950FF;
        C.SetPos(12, height - 8);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width - 24, 3, 0, 0, 1, 1);
        if (totalCount > 0 && progressRatio > 0) {
            C.DrawColor = #0x2CCB90FF;
            C.SetPos(12, height - 8);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', (width - 24)*progressRatio, 3, 0, 0, 1, 1);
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

function bool InternalOnDrawAccoladePoints(Canvas C)
{
    local float width, height, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local float pointsWidth, textHeight, iconSize;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local string pointsText;

    width = AccoladePointsPanel.ActualWidth();
    height = AccoladePointsPanel.ActualHeight();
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

    C.SetOrigin(AccoladePointsPanel.ActualLeft(), AccoladePointsPanel.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.DrawColor = #0x071C30F0;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);

    C.DrawColor = #0x24658CFF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.DrawColor = #0x24658CFF;
    C.SetPos(width - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(0, height - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);

    iconSize = FMin(24, height - 14);
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(14, (height - iconSize) * 0.5);
    C.DrawTileClipped(
        class'BTClient_Resources'.default.AccoladePointsIcon,
        iconSize,
        iconSize,
        0,
        0,
        128,
        128
    );

    if (CRI == none) {
        pointsText = "...";
    } else {
        pointsText = string(CRI.APoints);
    }

    C.StrLen(pointsText, pointsWidth, textHeight);
    C.DrawColor = #0xC1D0DEFF;
    C.SetPos(14 + iconSize + 8, (height - textHeight) * 0.5);
    C.DrawTextClipped("ACCOLADE POINTS");
    C.DrawColor = #0xFFD45CFF;
    C.SetPos(width - pointsWidth - 14, (height - textHeight) * 0.5);
    C.DrawTextClipped(pointsText);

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

function InternalOnDrawItem(Canvas C, int Item, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local GUIVertImageList list;
    local int listIndex, relativeItem;
    local BTClient_ClientReplication.sAchievementState achievement;
    local bool bHovered;
    local float hoverAge;

    if (CRI == none || Item < 0 || Item >= CRI.AchievementsStates.Length) {
        return;
    }

    list = AchievementsListBox.List;
    listIndex = list.FindItem(Item);
    relativeItem = listIndex - list.Top;
    if (listIndex == -1 || relativeItem < 0 || relativeItem >= list.NoVisibleRows*list.NoVisibleCols) {
        return;
    }

    // Use the native hit-test grid so filtered cards stay inside their own cells.
    X = list.ClientBounds[0] + (relativeItem % list.NoVisibleCols)*list.ItemWidth + list.HorzBorder*0.5;
    Y = list.ClientBounds[1] + (relativeItem/list.NoVisibleCols)*list.ItemHeight + list.VertBorder*0.5;
    W = FMin(list.ItemWidth - list.HorzBorder, list.ClientBounds[2] - X);
    H = FMin(list.ItemHeight - list.VertBorder, list.ClientBounds[3] - Y);
    achievement = CRI.AchievementsStates[Item];
    bHovered = (Item == HoveredAchievementItem);
    hoverAge = PlayerOwner().Level.TimeSeconds - AchievementHoverStartedAt;
    DrawAchievementCard(C, achievement, list.Elements[listIndex].Image, X, Y, W, H,
        bSelected || bPending, false, achievement.bCanUseAsTitle && achievement.bEarned && CRI.Title ~= achievement.Title,
        none, bHovered, hoverAge);
}

static final function string GetAchievementStatusText(bool bEarned, int progress, int count)
{
    if (bEarned) {
        return "Completed";
    }
    if (count > 0) {
        return string(Clamp(progress, 0, count)) $ " / " $ string(count);
    }
    return "Not started";
}

static final function string GetAchievementPointsText(int points)
{
    return string(points) @ Eval(points == 1, "pt", "pts");
}

static final function DrawAchievementCard(
    Canvas C,
    BTClient_ClientReplication.sAchievementState achievement,
    Material icon,
    float X,
    float Y,
    float W,
    float H,
    bool bSelected,
    optional bool bCompact,
    optional bool bPersonalTitle,
    optional Font summaryFont,
    optional bool bHovered,
    optional float hoverAge)
{
    local int descriptionLines, titleLines;
    local float iconSize, contentX, contentWidth, titleWidth, titleHeight, footerTop;
    local float pointsWidth, textHeight, progressRatio, badgeWidth, badgeHeight;
    local float bracketStretch;
    local float badgeTextWidth, badgeTextHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor;
    local Font oldFont, cardFont;
    local string pointsText, statusText;

    if (W <= 0 || H <= 0) {
        return;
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

    C.SetOrigin(int(X), int(Y));
    C.SetClip(W, H);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    cardFont = C.Font;
    C.bCenter = false;
    C.Style = 1;
    C.SetPos(0, 0);
    C.DrawColor = #0x091E31FF;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    if (achievement.bEarned) {
        C.SetPos(-100, -64);
        C.DrawColor = achievement.EffectColor;
        C.DrawTileClipped(Shader'Achievement_Effect', W + 100, H + 64, 0, 0, 110, 128);
    }
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFill(C, W, H);
    }

    iconSize = FMax(0, FMin(FMin(H - 28, W*0.22), 84));
    contentX = iconSize + 24;
    contentWidth = FMax(0, W - contentX - 12);
    footerTop = H - 32;
    titleLines = 2;
    if (bCompact) {
        iconSize = FMin(iconSize, 44);
        contentX = iconSize + 20;
        contentWidth = FMax(0, W - contentX - 12);
        footerTop = H - 28;
        if (H < 78) {
            titleLines = 1;
        }
    }

    titleWidth = contentWidth;
    if (bPersonalTitle) {
        C.StrLen("IN USE", badgeTextWidth, badgeTextHeight);
        badgeWidth = badgeTextWidth + 12;
        badgeHeight = badgeTextHeight + 4;
        titleWidth = FMax(0, contentWidth - badgeWidth - 8);
    }

    // Keep the animated effect visible behind the icon and soften it under text.
    C.SetPos(contentX - 8, 2);
    C.DrawColor = #0x071725BC;
    C.Style = 5;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W - contentX + 6, H - 4, 0, 0, 1, 1);
    if (icon != none && iconSize > 0) {
        C.SetPos(10, (H - iconSize)*0.5);
        C.DrawColor = class'HUD'.default.WhiteColor;
        if (!achievement.bEarned) {
            C.DrawColor.A = 150;
        }
        C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
    }

    C.Style = 1;
    C.DrawColor = #0xF4F7FAFF;
    titleHeight = DrawAchievementText(C, class'BTStaticUtils'.static.TrophyCardTitle(achievement.Title),
        contentX, 12, titleWidth, titleLines, true);
    if (bPersonalTitle) {
        C.DrawColor = #0xFFD45CFF;
        C.SetPos(W - badgeWidth - 10, 8);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', badgeWidth, badgeHeight, 0, 0, 1, 1);
        C.DrawColor = #0x091E31FF;
        C.SetPos(W - badgeWidth - 4, 9);
        C.DrawTextClipped("IN USE");
    }
    if (bCompact) {
        if (summaryFont != none) {
            C.Font = summaryFont;
        }
        C.StrLen("T", pointsWidth, textHeight);
        descriptionLines = Clamp(int((footerTop - titleHeight - 22.0)/(textHeight + 3.0)), 0, 2);
        if (descriptionLines > 0) {
            C.DrawColor = #0xAFC2D2FF;
            DrawAchievementText(C, achievement.Description, contentX, titleHeight + 14.0, contentWidth, descriptionLines);
        }
        C.Font = cardFont;
    } else {
        C.StrLen("T", pointsWidth, textHeight);
        descriptionLines = Clamp(int((footerTop - titleHeight - 28)/(textHeight + 3)), 0, 3);
        C.DrawColor = #0xAFBECCFF;
        DrawAchievementText(C, achievement.Description, contentX, titleHeight + 18, contentWidth, descriptionLines);
    }

    statusText = GetAchievementStatusText(achievement.bEarned, achievement.Progress, achievement.Count);
    pointsText = GetAchievementPointsText(achievement.Points);
    C.StrLen(pointsText, pointsWidth, textHeight);
    C.DrawColor = #0xB1C6D8FF;
    if (achievement.bEarned) {
        C.DrawColor = #0x7CE9BCFF;
    }
    C.SetPos(contentX, footerTop);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, statusText, contentWidth - pointsWidth - 12));
    C.DrawColor = #0xFFD45CFF;
    C.SetPos(W - pointsWidth - 12, footerTop);
    C.DrawTextClipped(pointsText);

    if (achievement.Count > 0) {
        progressRatio = float(Clamp(achievement.Progress, 0, achievement.Count))/float(achievement.Count);
        if (achievement.bEarned) {
            progressRatio = 1;
        }
        C.DrawColor = #0x1E3B50FF;
        C.SetPos(contentX, H - 12);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', contentWidth, 4, 0, 0, 1, 1);
        if (progressRatio > 0) {
            C.DrawColor = #0x2CCB90FF;
            C.SetPos(contentX, H - 12);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', contentWidth*progressRatio, 4, 0, 0, 1, 1);
        }
    }

    if (achievement.bEarned) {
        borderColor = #0x2C8F72FF;
    } else {
        borderColor = #0x35536BFF;
    }
    C.DrawColor = borderColor;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, H - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);
    C.SetPos(W - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionBrackets(C, W, H, bracketStretch);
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
}

function string GetChatPing(GUIComponent target, int index)
{
    local BTClient_ClientReplication.sAchievementState achievement;

    if (target != AchievementsListBox.List || CRI == none || index < 0 || index >= CRI.AchievementsStates.Length) {
        return "";
    }
    achievement = CRI.AchievementsStates[index];
    return "[Achievement]" @ achievement.Title @ "-" @ GetAchievementStatusText(
        achievement.bEarned, achievement.Progress, achievement.Count);
}

private function bool LayoutSections(Canvas C)
{
    local float x, y, w, h, bar, recent, footer;

    CategoriesBackground.ContentBounds(x, y, w, h);
    bar = FMax(44, h * 0.06);
    footer = FClamp(h * 0.07, 28, 48);
    TitlePicker.SetPosition(x, y, w, bar, true);
    CategoriesListBox.SetPosition(x, y + bar + 6, w, FMax(0, h - bar - footer - 12), true);
    AccoladePointsPanel.SetPosition(x, y + h - footer, w, footer, true);

    AchievementsBackground.ContentBounds(x, y, w, h);
    recent = (h - 8) * 0.48;
    SummaryRecentPanel.SetPosition(x, y, w, recent, true);
    SummaryProgressPanel.SetPosition(x, y + recent + 8, w, h - recent - 8, true);
    RecentPreviousButton.SetPosition(x + w - 70, y, 32, 44, true);
    RecentNextButton.SetPosition(x + w - 32, y, 32, 44, true);
    SearchBox.SetPosition(x, y, w * 0.55 - 6, bar, true);
    StatusFilter.SetPosition(x + w * 0.55, y, w * 0.29 - 6, bar, true);
    ResetFiltersButton.SetPosition(x + w * 0.84, y, w * 0.16, bar, true);
    SummaryPanel.SetPosition(x, y + bar + 6, w, footer, true);
    AchievementsListBox.SetPosition(x, y + bar + footer + 12, w, FMax(0, h - bar - footer - 12), true);
    return false;
}

defaultproperties
{
    OnPreDraw=LayoutSections
    OnKeyEvent=OnKeyEvent
    TileMat=Texture'BTScoreBoardBG'

    begin object class=BTGUI_SectionPanel name=oCategoriesBackground
        WinWidth=0.290
        WinHeight=0.983
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="CATEGORIES"
    end object
    CategoriesBackground=oCategoriesBackground

    Begin Object Class=BTGUI_PersonalTitlePicker Name=oTitlePicker
        WinWidth=0.270
        WinHeight=0.052
        WinLeft=0.010
        WinTop=0.070
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.90
    End Object
    TitlePicker=oTitlePicker

    begin object class=BTGUI_CategoryTreeListBox name=oCategoriesListBox
        WinWidth=0.270000
        WinHeight=0.700000
        WinLeft=0.010000
        WinTop=0.140000
    end object
    CategoriesListBox=oCategoriesListBox

    Begin Object Class=GUIImage Name=oAccoladePointsPanel
        WinWidth=0.25
        WinHeight=0.060
        WinLeft=0.02
        WinTop=0.860
        bBoundToParent=true
        bScaleToParent=true
        Image=none
        ImageColor=(R=255,G=255,B=255,A=0)
        ImageRenderStyle=MSTY_Alpha
        ImageStyle=ISTY_Stretched
        OnDraw=InternalOnDrawAccoladePoints
    End Object
    AccoladePointsPanel=oAccoladePointsPanel

    begin object class=BTGUI_SectionPanel name=oAchievementsBackground
        WinWidth=0.700000
        WinHeight=0.983
        WinLeft=0.300000
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="ACCOLADES"
    end object
    AchievementsBackground=oAchievementsBackground

    Begin Object Class=BTGUI_SearchEditBox Name=oSearchBox
        StyleName="BTEditBox"
        Hint="Search accolades by title or description in this category"
        WinWidth=0.380
        WinHeight=0.045000
        WinLeft=0.320
        WinTop=0.065000
        bBoundToParent=true
        bScaleToParent=true
    End Object
    SearchBox=oSearchBox

    Begin Object Class=BTGUI_ComboBox Name=oStatusFilter
        Hint="Filter accolades by completion status"
        WinWidth=0.180000
        WinHeight=0.045000
        WinLeft=0.710000
        WinTop=0.065000
        bBoundToParent=true
        bScaleToParent=true
    End Object
    StatusFilter=oStatusFilter

    Begin Object Class=GUIButton Name=oResetFiltersButton
        Caption="Reset"
        Hint="Clear the search and show all accolade statuses"
        FontScale=FNS_Small
        WinWidth=0.08
        WinHeight=0.045
        WinLeft=0.90
        WinTop=0.065
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnResetFilters
    End Object
    ResetFiltersButton=oResetFiltersButton

    Begin Object Class=GUIImage Name=oSummaryPanel
        WinWidth=0.660000
        WinHeight=0.080000
        WinLeft=0.320000
        WinTop=0.125000
        bBoundToParent=true
        bScaleToParent=true
        Image=None
        OnDraw=InternalOnDrawSummary
    End Object
    SummaryPanel=oSummaryPanel

    Begin Object Class=GUIImage Name=oSummaryRecentPanel
        WinWidth=0.660000
        WinHeight=0.390000
        WinLeft=0.320000
        WinTop=0.065000
        bBoundToParent=true
        bScaleToParent=true
        Image=None
        Hint="Accolades unlocked during this play session"
    End Object
    SummaryRecentPanel=oSummaryRecentPanel

    Begin Object Class=GUIImage Name=oSummaryProgressPanel
        WinWidth=0.660000
        WinHeight=0.430000
        WinLeft=0.320000
        WinTop=0.475000
        bBoundToParent=true
        bScaleToParent=true
        Image=None
        Hint="Accolade completion and points progress by category"
        OnDraw=InternalOnDrawProgressSummary
    End Object
    SummaryProgressPanel=oSummaryProgressPanel

    Begin Object Class=GUIButton Name=oRecentPreviousButton
        Caption="<"
        Hint="Show newer accolades"
        StyleName="BTButton"
        FontScale=FNS_Small
        WinWidth=0.028000
        WinHeight=0.040000
        WinLeft=0.915000
        WinTop=0.072000
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnPreviousRecentPage
    End Object
    RecentPreviousButton=oRecentPreviousButton

    Begin Object Class=GUIButton Name=oRecentNextButton
        Caption=">"
        Hint="Show older accolades"
        StyleName="BTButton"
        FontScale=FNS_Small
        WinWidth=0.028000
        WinHeight=0.040000
        WinLeft=0.945000
        WinTop=0.072000
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnNextRecentPage
    End Object
    RecentNextButton=oRecentNextButton

    Begin Object Class=BTGUI_ContextMenu Name=oAchievementContextMenu
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object

    begin object class=BTGUI_VertImageListBox name=oAchievementsListBox
        WinWidth=0.660000
        WinHeight=0.690000
        WinLeft=0.320000
        WinTop=0.220000
        bBoundToParent=true
        bScaleToParent=true

        CellStyle=Cell_FixedCount
        NoVisibleRows=3
        NoVisibleCols=2
        TabOrder=0

        VertBorder=8
        HorzBorder=8

        ContextMenu=oAchievementContextMenu
    end object
    AchievementsListBox=oAchievementsListBox
}
