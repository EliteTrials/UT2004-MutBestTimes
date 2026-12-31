// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_MapVoteMultiColumnList extends MapVoteMultiColumnList;

const MapNamePadding = 5.0;
const HubDisclosureWidth = 16.0;

struct MapVoteRow
{
    var int MapIndex, Sublevel;
};

struct ExpandedHub
{
    var string MapName;
    var int VisibleSublevelCount;
    var bool bLocalSublevelsLoaded;
    var array<BTClient_VRI.MapVoteItem> LocalSublevels;
};

struct HolderFlagEntry
{
    var string CountryCode;
    var Texture Flag;
};

struct MapIconRegion
{
    var float X, Y, Width, Height;
};

struct MapRowIconRegions
{
    var int Row, ItemIndex;
    var MapIconRegion Trophy, Medals, PersonalBest, Checkpoint, Country;
};

var private transient array<HolderFlagEntry> HolderFlags;
// Use the last drawn bounds so tooltips follow the same clipping and spacing as the icons.
var private transient array<MapRowIconRegions> VisibleIconRegions;
var private GUIToolTip MapIconToolTip;
var private array<BTClient_VRI.MapVoteItem> LocalMaps;
var private array<MapVoteRow> Rows;
var private array<ExpandedHub> ExpandedHubs;
var private BTClient_MutatorReplicationInfo LocalMRI;
var private bool bLocalMaps;
var private int LoadedSourceCount;
var private int HoveredItemIndex;
var private float HoverStartedAt;

function Free()
{
    LocalMRI = none;
    super.Free();
}

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent( MyController, MyOwner );
    Style = Controller.GetStyle( "BTHUD", FontScale );
    SetTooltip(MapIconToolTip);
    OnPreDraw = UpdateMapRowHover;
    HoveredItemIndex = -1;
}

private function bool UpdateMapRowHover(Canvas C)
{
    local int hoveredIndex;

    hoveredIndex = -1;
    if (IsInClientBounds() && ItemsPerPage > 0) {
        hoveredIndex = CalculateIndex(true);
    }
    if (hoveredIndex != HoveredItemIndex) {
        HoveredItemIndex = hoveredIndex;
        HoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

private static function SetIconRegion(out MapIconRegion region, float x, float y, float width, float height)
{
    region.X = x;
    region.Y = y;
    region.Width = width;
    region.Height = height;
}

private static function bool ContainsIconPoint(MapIconRegion region, float x, float y)
{
    return x >= region.X && x < region.X + region.Width && y >= region.Y && y < region.Y + region.Height;
}

private function string GetHoveredMapIconHint()
{
    local int row, visibleRow, itemIndex;
    local float x, y;
    local MapRowIconRegions regions;
    local BTClient_VRI.MapVoteItem mapEntry;

    if (!IsInClientBounds() || ItemsPerPage <= 0) {
        return "";
    }

    row = CalculateIndex(true);
    visibleRow = row - Top;
    if (row < 0 || row >= SortData.Length || visibleRow < 0 || visibleRow >= VisibleIconRegions.Length) {
        return "";
    }
    regions = VisibleIconRegions[visibleRow];
    itemIndex = SortData[row].SortItem;
    if (regions.Row != row || regions.ItemIndex != itemIndex) {
        return "";
    }

    x = Controller.MouseX;
    y = Controller.MouseY;
    if (ContainsIconPoint(regions.Trophy, x, y)) {
        return "Daily trophy challenge for this map";
    }
    if (ContainsIconPoint(regions.Checkpoint, x, y)) {
        return "Time set using a checkpoint";
    }
    if (ContainsIconPoint(regions.PersonalBest, x, y) && GetMapEntry(itemIndex, mapEntry)) {
        return Eval(mapEntry.SublevelCount > 0, "You have a personal best on this map or one of its trials",
            "You have a personal best here");
    }
    if (ContainsIconPoint(regions.Medals, x, y) && GetMapEntry(itemIndex, mapEntry)) {
        return class'BTStaticUtils'.static.GetRecordMedalHint(mapEntry.MedalMask, true);
    }
    if (ContainsIconPoint(regions.Country, x, y) && GetMapEntry(itemIndex, mapEntry)) {
        return "Country: " $ mapEntry.HolderCountryCode;
    }

    return "";
}

private function GUIToolTip BeginMapIconTooltip()
{
    local string iconHint;

    iconHint = GetHoveredMapIconHint();
    if (iconHint == "") {
        return none;
    }

    SetToolTipText(iconHint);
    return ToolTip.EnterArea();
}

private function bool UpdateMapIconTooltip(GUIComponent sender)
{
    local string iconHint;

    iconHint = GetHoveredMapIconHint();
    if (iconHint == "") {
        if (Controller.MouseOver == ToolTip) {
            ToolTip.LeaveArea();
        }
    } else if (Controller.MouseOver != ToolTip || ToolTip.Text != iconHint) {
        SetToolTipText(iconHint);
        Controller.MouseOver = ToolTip.EnterArea();
    }

    return false;
}

function float InternalGetItemHeight( Canvas C )
{
    local float xl, yl;

    Style.TextSize( C, MenuState, "T", xl, yl, FontScale );
    return yl + 8;
}

function string GetSelectedMapName()
{
    return GetMapNameAtRow(Index);
}

final function string GetMapNameAtRow(int row)
{
    local BTClient_VRI.MapVoteItem mapEntry;

    if (row >= 0 && row < SortData.Length) {
        GetMapEntry(SortData[row].SortItem, mapEntry);
    }
    return mapEntry.MapName;
}

final function int GetMapIndexAtRow(int row)
{
    if (row < 0 || row >= SortData.Length) {
        return -1;
    }
    return Rows[SortData[row].SortItem].MapIndex;
}

final function int FindMapRow(int mapIndex, optional string mapName)
{
    local int i, row, parentRow;
    local BTClient_VRI.MapVoteItem mapEntry;

    if (mapIndex < 0) {
        return -1;
    }

    parentRow = -1;
    // The scan stops at the hub for a map-only lookup. A child selection can
    // use its record name to survive refreshes of the visible row indices.
    for (i = 0; i < Rows.Length; ++i) {
        if (Rows[i].MapIndex != mapIndex) {
            continue;
        }
        row = GetListIndex(i);
        if (Rows[i].Sublevel == -1) {
            if (mapName == "") {
                return row;
            }
            parentRow = row;
        }
        if (GetMapEntry(i, mapEntry) && mapEntry.MapName ~= mapName) {
            return row;
        }
    }

    return parentRow;
}

final function int GetLocalMapCount()
{
    return LocalMaps.Length;
}

final function int GetMatchingMapCount()
{
    return MapVoteData.Length;
}

function int GetSelectedMapIndex()
{
    return GetMapIndexAtRow(Index);
}

final function bool GetSelectedMapEntry(out BTClient_VRI.MapVoteItem mapEntry)
{
    return Index >= 0 && Index < SortData.Length && GetMapEntry(SortData[Index].SortItem, mapEntry);
}

final function bool IsSelectedSublevel()
{
    return Index >= 0 && Index < SortData.Length && Rows[SortData[Index].SortItem].Sublevel >= 0;
}

private function bool GetMapEntry(int itemIndex, out BTClient_VRI.MapVoteItem mapEntry)
{
    local int mapIndex, sublevel;

    mapIndex = Rows[itemIndex].MapIndex;
    sublevel = Rows[itemIndex].Sublevel;
    if (sublevel < 0) {
        return GetRootMapEntry(mapIndex, mapEntry);
    }
    if (bLocalMaps) {
        mapEntry = ExpandedHubs[mapIndex].LocalSublevels[sublevel];
        return true;
    }
    return VRI != none && BTClient_VRI(VRI).GetMapVoteSublevel(mapIndex, sublevel, mapEntry);
}

final function bool GetRootMapEntry(int mapIndex, out BTClient_VRI.MapVoteItem mapEntry)
{
    if (bLocalMaps) {
        if (mapIndex < 0 || mapIndex >= LocalMaps.Length) {
            return false;
        }
        mapEntry = LocalMaps[mapIndex];
        return true;
    }
    return VRI != none && BTClient_VRI(VRI).GetMapVoteItem(mapIndex, mapEntry);
}

// Ugly copy from parent, to add additional column rendering style.
function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local float CellLeft, CellWidth, oldClipX, trophySize, flagWidth, flagHeight;
    local float hoverAge, bracketStretch;
    local GUIStyles DrawStyle;
    local string timeTxt, recordsCountTxt, mapRatingTxt, holderTxt, hoursTxt, mapName, sequenceTxt;
    local eMenuState oldState;
    local BTClient_VRI.MapVoteItem mapEntry;
    local int decimalPos, itemIndex, visibleRow;
    local MapRowIconRegions iconRegions;
    local Texture trophyIcon, holderFlag;
    local Color tierTint, oldTierColor;
    local bool bSublevel, bHovered;

    itemIndex = SortData[i].SortItem;
    bHovered = i == HoveredItemIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - HoverStartedAt;
    visibleRow = i - Top;
    if (visibleRow >= VisibleIconRegions.Length) {
        VisibleIconRegions.Length = visibleRow + 1;
    }
    if (!GetMapEntry(itemIndex, mapEntry) || mapEntry.MapName == "") {
        VisibleIconRegions[visibleRow].ItemIndex = -1;
        return;
    }
    iconRegions.Row = i;
    iconRegions.ItemIndex = itemIndex;

    bSublevel = Rows[itemIndex].Sublevel >= 0;
    mapName = mapEntry.MapName;
    if (mapEntry.DisplayName != "") {
        mapName = mapEntry.DisplayName;
    }

    hoursTxt = "-";
    recordsCountTxt = "-";
    if (mapEntry.bHasStats) {
        hoursTxt = string(mapEntry.PlayCentihours/100) $ "h";
        if (mapEntry.PlayCentihours > 0 && mapEntry.PlayCentihours < 100) {
            hoursTxt = "<1h";
        }
        recordsCountTxt = string(mapEntry.RecordCount);
    }

    holderTxt = mapEntry.HolderName;
    if (mapEntry.BestTime > 0.0 || holderTxt != "") {
        timeTxt = class'BTClient_Interaction'.static.FormatTime(mapEntry.BestTime);
    }
    if (holderTxt == "") {
        holderTxt = "-";
    }

    mapRatingTxt = "-";
    if (mapEntry.Tier > 0.0) {
        mapRatingTxt = string(mapEntry.Tier);
        decimalPos = InStr(mapRatingTxt, ".");
        if (decimalPos >= 0) {
            mapRatingTxt = Left(mapRatingTxt, decimalPos + 3);
        }
    }
    Y += 2;
    H -= 2;

    C.Style = 1;
    C.SetPos( X, Y );
    C.DrawColor = #0x102B40FF;
    if (bSelected) {
        C.DrawColor = #0x20465BFF;
    }
    C.Style = 5;
    C.DrawTile( Texture'BTScoreBoardBG', W, H, 0, 0, 256, 256 );
    C.Style = 1;
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(
            C, X, Y, W, H, byte(100.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge)));
    }
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, X, Y, W, H, bracketStretch);
    }

    // Draw the selection border
    DrawStyle = Style;

    oldState = MenuState;
    if (!mapEntry.bEnabled) {
        MenuState = MSAT_Disabled;
    } else {
        MenuState = MSAT_Blurry;
    }

    C.DrawColor = #0xFFFFFFFF;
    GetCellLeftWidth( 0, CellLeft, CellWidth );
    CellLeft += MapNamePadding;
    CellWidth -= MapNamePadding;
    if (CellWidth >= HubDisclosureWidth) {
        if (mapEntry.SublevelCount > 0) {
            DrawHubDisclosure(C, DrawStyle, mapEntry, CellLeft, Y, H);
        } else if (bSublevel) {
            DrawSublevelConnector(C, CellLeft, Y, H);
            CellLeft += HubDisclosureWidth;
            CellWidth -= HubDisclosureWidth;
        }
        CellLeft += HubDisclosureWidth;
        CellWidth -= HubDisclosureWidth;
    }
    if ((mapEntry.Flags & class'BTClient_VRI'.default.MVF_DailyTrophy) != 0 && CellWidth >= 30.0 && H > 2.0) {
        trophyIcon = Texture'DossierTrophiesIcon';
        trophySize = FMin(16.0, H - 2.0);
        CellWidth -= trophySize + 6.0;
        C.Style = 5;
        C.DrawColor = #0xFFFFFFFF;
        SetIconRegion(iconRegions.Trophy, CellLeft + CellWidth + 2.0, Y + (H - trophySize)*0.5, trophySize, trophySize);
        C.SetPos(iconRegions.Trophy.X, iconRegions.Trophy.Y);
        C.DrawTile(trophyIcon, trophySize, trophySize, 0, 0, trophyIcon.USize, trophyIcon.VSize);
        C.Style = 1;
    }
    DrawStyle.FontColors[0] = GetColumnColor( 0 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        mapName, FontScale );

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 1 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        recordsCountTxt, FontScale );

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 2 );
    DrawMapTime(C, DrawStyle, CellLeft, Y, CellWidth, H, timeTxt,
        (mapEntry.Flags & class'BTClient_VRI'.default.MVF_PersonalBest) != 0,
        (mapEntry.Flags & class'BTClient_VRI'.default.MVF_Checkpoint) != 0, mapEntry.MedalMask, iconRegions);

    GetCellLeftWidth( 3, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 3 );
    oldClipX = C.ClipX;
    C.ClipX = FMin(oldClipX, CellLeft + FMax(0.0, CellWidth - 6.0));
    if (mapEntry.HolderCountryCode != "") {
        holderFlag = GetHolderFlag(mapEntry.HolderCountryCode);
        class'BTClient_CountryFlags'.static.GetCountryFlagSize(H, flagWidth, flagHeight);
        if (holderFlag != none && CellWidth > flagWidth + 18.0) {
            C.Style = 5;
            C.DrawColor = class'HUD'.default.WhiteColor;
            SetIconRegion(iconRegions.Country, CellLeft, Y + (H - flagHeight)*0.5, flagWidth, flagHeight);
            C.SetPos(iconRegions.Country.X, iconRegions.Country.Y);
            C.DrawTile(holderFlag, flagWidth, flagHeight, 0, 0, 128, 96);
            C.Style = 1;
            CellLeft += flagWidth + 5.0;
            CellWidth -= flagWidth + 5.0;
        }
    }
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Left,
        holderTxt, FontScale );
    C.ClipX = oldClipX;

    GetCellLeftWidth( 4, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 4 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        hoursTxt, FontScale );

    GetCellLeftWidth( 5, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor(5);
    if (bLocalMaps) {
        tierTint = mapEntry.LocalTierTint;
    } else if (mapEntry.Tier > 0.0 && BTClient_VRI(VRI) != none) {
        tierTint = BTClient_VRI(VRI).GetMapVoteTierTint(mapEntry.TierCategory);
    }
    oldTierColor = DrawStyle.FontColors[MenuState];
    if (tierTint.A != 0) {
        DrawStyle.FontColors[MenuState] = tierTint;
    }
    DrawStyle.DrawText(C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Right,
        mapRatingTxt, FontScale);
    DrawStyle.FontColors[MenuState] = oldTierColor;

    if (!bLocalMaps) {
        sequenceTxt = "-";
        if (mapEntry.Sequence >= 0) {
            sequenceTxt = string(mapEntry.Sequence);
        }
        GetCellLeftWidth(6, CellLeft, CellWidth);
        DrawStyle.FontColors[0] = GetColumnColor(6);
        DrawStyle.DrawText(C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Right,
            sequenceTxt, FontScale);
    }

    DrawStyle.FontColors[0] = DrawStyle.default.FontColors[0];
    MenuState = oldState;
    VisibleIconRegions[visibleRow] = iconRegions;
}

private function DrawHubDisclosure(
    Canvas C,
    GUIStyles drawStyle,
    BTClient_VRI.MapVoteItem mapEntry,
    float X,
    float Y,
    float H)
{
    local string mark;

    mark = "+";
    if (IsHubExpanded(mapEntry.VoteIndex, mapEntry.MapName)) {
        mark = "-";
        if (!bLocalMaps && !BTClient_VRI(VRI).AreMapVoteSublevelsReady(mapEntry.VoteIndex)) {
            mark = "...";
        }
    }
    drawStyle.FontColors[0] = #0x77C5D8FF;
    drawStyle.DrawText(C, MenuState, X, Y, HubDisclosureWidth, H, TXTA_Center, mark, FontScale);
}

private function DrawSublevelConnector(Canvas C, float X, float Y, float H)
{
    X += HubDisclosureWidth*0.5;
    C.DrawColor = #0x28516AFF;
    C.SetPos(X, Y - 2.0);
    C.DrawTile(Texture'Engine.WhiteTexture', 1.0, H*0.5 + 2.0, 0, 0, 1, 1);
    C.SetPos(X, Y + H*0.5);
    C.DrawTile(Texture'Engine.WhiteTexture', HubDisclosureWidth*0.5, 1.0, 0, 0, 1, 1);
    C.DrawColor = #0xFFFFFFFF;
}

private function DrawMapTime(
    Canvas C,
    GUIStyles drawStyle,
    float X,
    float Y,
    float W,
    float H,
    string timeText,
    bool bHasPersonalBest,
    bool bCheckpoint,
    byte medalMask,
    out MapRowIconRegions iconRegions)
{
    local float textWidth, textHeight, availableWidth, iconSize, checkpointX, medalWidth;
    local Color timeColor;

    if (W <= 0.0) {
        return;
    }
    if (timeText != "") {
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, textWidth, textHeight);
    }
    if (medalMask != 0 && H > 4.0) {
        medalWidth = FMin(class'BTStaticUtils'.static.GetCompactMedalWidth(medalMask, H - 4.0),
            FMin(W*0.40, W - textWidth - 6.0 - 20.0*(int(bHasPersonalBest) + int(bCheckpoint))));
        if (medalWidth >= 10.0) {
            W -= medalWidth + 4.0;
            SetIconRegion(iconRegions.Medals, X + W + 2.0, Y + 2.0, medalWidth, H - 4.0);
            class'BTStaticUtils'.static.DrawRecordMedals(
                C, medalMask, iconRegions.Medals.X, iconRegions.Medals.Y, medalWidth, H - 4.0,
                class'HUD'.default.WhiteColor, 0, true);
        }
    }

    availableWidth = W;
    if ((bHasPersonalBest || bCheckpoint) && W >= 24.0) {
        iconSize = FClamp(H - 4.0, 0.0, FMin(16.0, W*0.20));
        availableWidth -= iconSize + 8.0;
        checkpointX = X + W - iconSize - 4.0;
        if (bHasPersonalBest && bCheckpoint) {
            availableWidth -= iconSize + 4.0;
            checkpointX -= iconSize + 4.0;
        }
    }

    timeColor = GetColumnColor(2);
    if (bCheckpoint) {
        timeColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    }
    if (timeText != "") {
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
            C, X, Y + (H - textHeight)*0.5, timeText, timeColor, availableWidth
        );
    } else {
        drawStyle.DrawText(C, MenuState, X, Y, availableWidth, H, TXTA_Left, "-", FontScale);
    }

    if (bCheckpoint && iconSize > 0.0) {
        SetIconRegion(iconRegions.Checkpoint, checkpointX, Y + (H - iconSize)*0.5, iconSize, iconSize);
        C.SetPos(iconRegions.Checkpoint.X, iconRegions.Checkpoint.Y);
        C.DrawColor = timeColor;
        C.Style = 5;
        C.DrawTile(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);
        C.Style = 1;
    }
    if (bHasPersonalBest && iconSize > 0.0) {
        SetIconRegion(iconRegions.PersonalBest, X + W - iconSize - 4.0, Y + (H - iconSize)*0.5, iconSize, iconSize);
        C.SetPos(iconRegions.PersonalBest.X, iconRegions.PersonalBest.Y);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTile(Texture'PersonalRecordIcon', iconSize, iconSize, 0, 0, 64, 64);
        C.Style = 1;
    }
}

function Color GetColumnColor( int column )
{
    if (column == 4 || column == 1 || column == 5 || column == 6) {
        return #0x9AAFC1FF;
    }

    switch( column )
    {
        case 4:
            return #0x666666FF;

        case 0:
            return #0xFFFFFFFF;

        case 1:
            return #0x666666FF;

        case 2:
            return #0xCCCCAAFF;

        case 3:
            return #0xFFFFFFFF;

        case 5:
            return #0x666666FF;

        case 6:
            return #0x666666FF;
    }
    return #0xFFFFFFFF;
}

static function string MyPadLeft( string Src, byte StrLen, optional string PadStr )
{
    if ( PadStr == "" )
        PadStr = " ";

    while ( Len(Src) < StrLen )
        Src = PadStr $ Src;

    return src;
}

function string GetSortString(int i)
{
    local BTClient_VRI.MapVoteItem mapEntry;
    local string sublevelKey;
    local int mapIndex;

    if (!GetMapEntry(i, mapEntry)) {
        return "";
    }
    mapIndex = Rows[i].MapIndex;
    if (Rows[i].Sublevel == -1) {
        return GetMapGroupSortKey(mapEntry, mapIndex) $ string(int(SortDescending));
    }

    sublevelKey = GetMapSortKey(mapEntry);
    if (!GetRootMapEntry(mapIndex, mapEntry)) {
        return "";
    }

    // Both rows share the hub's sort value and unique index. Reverse the row
    // type marker under descending sort so children still follow their hub.
    return GetMapGroupSortKey(mapEntry, mapIndex) $ string(int(!SortDescending)) $ sublevelKey $ Chr(1);
}

private function Texture GetHolderFlag(string countryCode)
{
    local int i;

    for (i = 0; i < HolderFlags.Length; ++i) {
        if (HolderFlags[i].CountryCode == countryCode) {
            return HolderFlags[i].Flag;
        }
    }
    HolderFlags.Length = i + 1;
    HolderFlags[i].CountryCode = countryCode;
    HolderFlags[i].Flag = class'BTClient_CountryFlags'.static.LoadCountryFlag(countryCode);
    return HolderFlags[i].Flag;
}

private function string GetMapGroupSortKey(BTClient_VRI.MapVoteItem mapEntry, int mapIndex)
{
    return GetMapSortKey(mapEntry) $ Chr(1) $ MyPadLeft(string(mapIndex), 8, "0") $ Chr(1);
}

private function string GetMapSortKey(BTClient_VRI.MapVoteItem mapEntry)
{
    switch (SortColumn) {
        // MapRating
        case 5:
            return MyPadLeft(string(Max(0, int(mapEntry.Tier*100.0))), 12, "0");

        case 0:
            if (mapEntry.DisplayName != "") {
                return Caps(mapEntry.DisplayName);
            }
            return Caps(mapEntry.MapName);

        case 2:
            return class'BTStaticUtils'.static.GetRecordTimeSortKey(mapEntry.BestTime);

        case 3:
            return Caps(class'GUIComponent'.static.StripColorCodes(mapEntry.HolderName));

        case 4:
            return MyPadLeft(string(mapEntry.PlayCentihours), 12, "0");

        case 1:
            return MyPadLeft(string(mapEntry.RecordCount), 12, "0");

        case 6:
            return MyPadLeft(string(Max(0, mapEntry.Sequence)), 8, "0");
    }

    return "";
}

final function LoadLocalList(array<BTClient_VRI.MapVoteItem> maps, BTClient_MutatorReplicationInfo MRI)
{
    LocalMaps = maps;
    LocalMRI = MRI;
    ExpandedHubs.Length = 0;
    bLocalMaps = true;
    ColumnHeadings.Length = 6;
    ColumnHeadingHints.Length = 6;
    InitColumnPerc.Length = 6;
    InitColumnPerc[0] = 0.35;
    InitColumnPerc[1] = 0.115;
    InitColumnPerc[2] = 0.195;
    InitColumnPerc[3] = 0.19;
    InitColumnPerc[4] = 0.08;
    InitColumnPerc[5] = 0.07;
    ColumnHeadings[2] = "Best Time";
    ColumnHeadingHints[4] = "Play time saved in this installation.";
    ColumnHeadingHints[1] = "Saved records across the map and its trial levels.";
    ColumnHeadingHints[2] = "Best saved map time. The checkpoint icon marks a checkpoint run. The checkmark indicates your personal best on the map or one of its trials.";
    SortColumn = 0;
    SortDescending = false;
    OnDrawItem = DrawItem;
}

final function FilterLocalList(string filter)
{
    local int i;

    filter = Caps(filter);
    Clear();
    for (i = 0; i < LocalMaps.Length; ++i) {
        if (filter == "" || InStr(Caps(LocalMaps[i].MapName), filter) >= 0) {
            MapVoteData[MapVoteData.Length] = i;
            AddMapRow(i, -1);
            AddSublevelRows(LocalMaps[i]);
        }
    }
    SortList();
}

final function bool UpdateOnlineList(
    BTClient_VRI voteRI,
    out array<int> voteIndices,
    string filter,
    bool bReset,
    bool bRefreshCachedItems)
{
    local BTClient_VRI.MapVoteItem mapEntry;
    local int i, previousItemCount;
    local string mapName;
    local bool bRefreshSortKeys;

    VRI = voteRI;
    OnDrawItem = DrawItem;
    bReset = bReset || voteIndices.Length < LoadedSourceCount;
    if (bReset) {
        Clear();
    }

    previousItemCount = ItemCount;
    filter = Locs(filter);
    for (i = LoadedSourceCount; i < voteIndices.Length; ++i) {
        if (voteRI.GetMapVoteItem(voteIndices[i], mapEntry)) {
            mapName = Locs(mapEntry.MapName);
            if (filter == "" || InStr(mapName, filter) >= 0 || MatchesFilter(mapName, filter)) {
                MapVoteData[MapVoteData.Length] = voteIndices[i];
                AddMapRow(voteIndices[i], -1);
                AddSublevelRows(mapEntry);
            }
        }
    }
    LoadedSourceCount = voteIndices.Length;

    if (bRefreshCachedItems && !bReset) {
        if (HaveSublevelRowsChanged(voteRI)) {
            RebuildVisibleRows();
            return true;
        }
        bRefreshSortKeys = SortColumn != 0 || Rows.Length != MapVoteData.Length;
        if (bRefreshSortKeys) {
            ChangeSortOrder();
        }
    }

    if (ItemCount != previousItemCount || bRefreshSortKeys) {
        SortList();
        return true;
    }
    return bReset;
}

function Clear()
{
    Rows.Length = 0;
    VisibleIconRegions.Length = 0;
    LoadedSourceCount = 0;
    super.Clear();
}

private function AddMapRow(int mapIndex, int sublevel)
{
    local int rowIndex;

    rowIndex = Rows.Length;
    Rows.Length = rowIndex + 1;
    Rows[rowIndex].MapIndex = mapIndex;
    Rows[rowIndex].Sublevel = sublevel;
    AddedItem();
}

private function bool IsHubExpanded(int mapIndex, string mapName)
{
    return mapIndex >= 0 && mapIndex < ExpandedHubs.Length && ExpandedHubs[mapIndex].MapName == mapName;
}

private function AddSublevelRows(BTClient_VRI.MapVoteItem mapEntry)
{
    local int i, sublevelCount, mapIndex;
    local array<BTClient_VRI.MapVoteItem> localSublevels;

    mapIndex = mapEntry.VoteIndex;
    if (mapEntry.SublevelCount <= 0 || !IsHubExpanded(mapIndex, mapEntry.MapName)) {
        return;
    }

    if (bLocalMaps) {
        if (!ExpandedHubs[mapIndex].bLocalSublevelsLoaded && LocalMRI != none) {
            LocalMRI.OnGetLocalMapSublevels(mapEntry, localSublevels);
            ExpandedHubs[mapIndex].LocalSublevels = localSublevels;
            ExpandedHubs[mapIndex].bLocalSublevelsLoaded = true;
        }
        sublevelCount = ExpandedHubs[mapIndex].LocalSublevels.Length;
    } else {
        BTClient_VRI(VRI).RequestMapVoteSublevels(mapIndex);
        sublevelCount = BTClient_VRI(VRI).GetMapVoteSublevelCount(mapIndex);
    }
    ExpandedHubs[mapIndex].VisibleSublevelCount = sublevelCount;
    for (i = 0; i < sublevelCount; ++i) {
        AddMapRow(mapIndex, i);
    }
}

private function bool HaveSublevelRowsChanged(BTClient_VRI voteRI)
{
    local int i, mapIndex, sublevelCount;
    local BTClient_VRI.MapVoteItem mapEntry;

    for (i = 0; i < MapVoteData.Length; ++i) {
        mapIndex = MapVoteData[i];
        if (mapIndex >= ExpandedHubs.Length || ExpandedHubs[mapIndex].MapName == ""
            || !voteRI.GetMapVoteItem(mapIndex, mapEntry)) {
            continue;
        }
        if (!IsHubExpanded(mapIndex, mapEntry.MapName) || mapEntry.SublevelCount == 0) {
            sublevelCount = 0;
        } else {
            voteRI.RequestMapVoteSublevels(mapIndex);
            sublevelCount = voteRI.GetMapVoteSublevelCount(mapIndex);
        }
        if (sublevelCount != ExpandedHubs[mapIndex].VisibleSublevelCount) {
            return true;
        }
    }
    return false;
}

private function RebuildVisibleRows()
{
    local int i, mapIndex;
    local BTClient_VRI.MapVoteItem mapEntry;

    Rows.Length = 0;
    VisibleIconRegions.Length = 0;
    super(GUIMultiColumnList).Clear();
    for (i = 0; i < MapVoteData.Length; ++i) {
        mapIndex = MapVoteData[i];
        if (GetRootMapEntry(mapIndex, mapEntry)) {
            if (mapIndex < ExpandedHubs.Length) {
                ExpandedHubs[mapIndex].VisibleSublevelCount = 0;
            }
            AddMapRow(mapIndex, -1);
            AddSublevelRows(mapEntry);
        }
    }
    SortList();
}

private function SetHubExpanded(BTClient_VRI.MapVoteItem mapEntry, bool bExpanded)
{
    local int mapIndex, oldTop;
    local string oldTopName;
    local bool bWasNotifying;

    mapIndex = mapEntry.VoteIndex;
    if (bExpanded) {
        if (mapIndex >= ExpandedHubs.Length) {
            ExpandedHubs.Length = mapIndex + 1;
        }
        ExpandedHubs[mapIndex].MapName = mapEntry.MapName;
    } else {
        ExpandedHubs[mapIndex].MapName = "";
    }
    oldTop = GetMapIndexAtRow(Top);
    oldTopName = GetMapNameAtRow(Top);
    bWasNotifying = bNotify;
    bNotify = false;
    RebuildVisibleRows();
    SetTopItem(Max(0, FindMapRow(oldTop, oldTopName)));
    bNotify = bWasNotifying;
    SetIndex(FindMapRow(mapIndex));
}

final function bool IsHubDisclosureClick()
{
    local int row;
    local float left, width, offset;
    local BTClient_VRI.MapVoteItem mapEntry;

    if (!IsInClientBounds() || ItemsPerPage <= 0) {
        return false;
    }
    GetCellLeftWidth(0, left, width);
    offset = Controller.MouseX - left - MapNamePadding;
    if (offset < 0.0 || offset >= HubDisclosureWidth || width < MapNamePadding + HubDisclosureWidth) {
        return false;
    }
    row = CalculateIndex(true);
    return row >= 0 && row < SortData.Length
        && GetMapEntry(SortData[row].SortItem, mapEntry) && mapEntry.SublevelCount > 0;
}

function bool InternalOnClick(GUIComponent sender)
{
    local BTClient_VRI.MapVoteItem mapEntry;

    if (IsHubDisclosureClick()) {
        GetMapEntry(SortData[CalculateIndex(true)].SortItem, mapEntry);
        SetHubExpanded(mapEntry, !IsHubExpanded(mapEntry.VoteIndex, mapEntry.MapName));
        return true;
    }
    return super.InternalOnClick(sender);
}

function bool MoveRight()
{
    local BTClient_VRI.MapVoteItem mapEntry;

    if (!GetSelectedMapEntry(mapEntry) || mapEntry.SublevelCount <= 0) {
        return super.MoveRight();
    }
    if (!IsHubExpanded(mapEntry.VoteIndex, mapEntry.MapName)) {
        SetHubExpanded(mapEntry, true);
    } else if (GetMapIndexAtRow(Index + 1) == mapEntry.VoteIndex) {
        SetIndex(Index + 1);
    }
    return true;
}

function bool MoveLeft()
{
    local BTClient_VRI.MapVoteItem mapEntry;

    if (!GetSelectedMapEntry(mapEntry)) {
        return super.MoveLeft();
    }
    if (IsSelectedSublevel()) {
        SetIndex(FindMapRow(mapEntry.VoteIndex));
        return true;
    }
    if (mapEntry.SublevelCount > 0 && IsHubExpanded(mapEntry.VoteIndex, mapEntry.MapName)) {
        SetHubExpanded(mapEntry, false);
        return true;
    }
    return super.MoveLeft();
}

final static function bool MatchesVotingMode(string mapName, string prefixes)
{
    local array<string> prefixList;

    Split(Locs(prefixes), ",", prefixList);
    return MatchesVotingPrefixes(mapName, prefixList);
}

final static function bool MatchesVotingPrefixes(string mapName, out array<string> prefixList)
{
    local int i;

    mapName = Locs(mapName);
    for (i = 0; i < prefixList.Length; ++i) {
        if (MatchesFilter(mapName, prefixList[i])) {
            return true;
        }
    }
    return false;
}

static final function int GetVotingModeSpecificity(string mapName, string prefixes)
{
    local array<string> filters;
    local string filter;
    local int i, specificity;

    mapName = Locs(mapName);
    Split(Locs(prefixes), ",", filters);
    for (i = 0; i < filters.Length; ++i) {
        filter = filters[i];
        if (MatchesFilter(mapName, filter)) {
            specificity = Max(specificity, Len(Repl(Repl(filter, "*", ""), "~", "")));
        }
    }
    return specificity;
}

private static function bool MatchesFilter(string test, string filter)
{
    local string f, t, v, k;
    local int i;

    // e.g. prefix: STR-*\d, mapname: STR-TechChallenge-01
    // becomes
    //  prefix: STR-*01
    f = filter;
    t = test;
    if( f == "*" )
    {
        return Left(t, 1) == f;
    }

    i = InStr(f, "##");
    if( i != -1 )
    {
        if( int(Right(t, 2)) == 0 )
            return false;

        f = Repl(f, "##", Right(t, 2));
    }

    i = InStr(f, "*");
    if( i == 0 )
    {
        v = Mid(f, i+1);
        if( Right( t, Len(v) ) == v )
            return true;
    }
    else if( i != -1 )
    {
        // f:"STR-*-D"
        // v="STR-"
        v = Left(f, i);
        // k="-D"
        k = Mid(f, i+1);
        if( Left(t, Len(v)) == v && Right(t, Len(k)) == k )
            return true;
    }

    if( Left(f, 1) == "~" && InStr(t, Mid(f, 1)) != -1 )
    {
        return true;
    }

    if( Left(t, Len(f)) == f )
    {
        return true;
    }
    return false;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    StyleName="BTMultiColumnList"
    SelectedStyleName="BTListSelection"
    SelectedBKColor=(R=255,G=255,B=255,A=255)

    InitColumnPerc(0)=0.325
    InitColumnPerc(1)=0.095
    InitColumnPerc(2)=0.205
    InitColumnPerc(3)=0.165
    InitColumnPerc(4)=0.070
    InitColumnPerc(5)=0.070
    InitColumnPerc(6)=0.070

    ColumnHeadings(0)="Map Name"
    ColumnHeadings(1)="Records"
    ColumnHeadings(2)="Best Time"
    ColumnHeadings(3)="Set By"
    ColumnHeadings(4)="Hours"
    ColumnHeadings(5)="Tier"
    ColumnHeadings(6)="Seq"

	ColumnHeadingHints(4)="Number of hours this map has been played for."
    ColumnHeadingHints(0)="Expand a hub with + or Right. Voting for a trial level votes for its hub. The trophy marks a daily reward."
    ColumnHeadingHints(1)="Ranked personal bests that players have set."
    ColumnHeadingHints(2)="Best time record on this map."
    ColumnHeadingHints(3)="Best time set by."
    ColumnHeadingHints(5)="Difficulty rating of this map."
    ColumnHeadingHints(6)="Sequence, The number of games that have been played since this map was last played."

    GetItemHeight=InternalGetItemHeight
    OnClick=InternalOnClick

    Begin Object Class=GUIToolTip Name=oMapIconToolTip
        bMultiLine=true
    End Object
    MapIconToolTip=oMapIconToolTip
    OnBeginTooltip=BeginMapIconTooltip
    OnHover=UpdateMapIconTooltip
}
