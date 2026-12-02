// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_MapVoteMultiColumnList extends MapVoteMultiColumnList;

var private array<BTClient_VRI.MapVoteItem> LocalMaps;
var private bool bLocalMaps;
var private int LoadedSourceCount;

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent( MyController, MyOwner );
    Style = Controller.GetStyle( "BTHUD", FontScale );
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
        mapEntry = GetMapEntry(SortData[row].SortItem);
    }
    return mapEntry.MapName;
}

final function int GetMapIndexAtRow(int row)
{
    if (row < 0 || row >= SortData.Length) {
        return -1;
    }
    return MapVoteData[SortData[row].SortItem];
}

final function int FindMapRow(int mapIndex)
{
    local int itemIndex;

    if (mapIndex >= 0) {
        for (itemIndex = 0; itemIndex < MapVoteData.Length; ++itemIndex) {
            if (MapVoteData[itemIndex] == mapIndex) {
                return GetListIndex(itemIndex);
            }
        }
    }

    return -1;
}

final function int GetLocalMapCount()
{
    return LocalMaps.Length;
}

function int GetSelectedMapIndex()
{
    return GetMapIndexAtRow(Index);
}

private function BTClient_VRI.MapVoteItem GetMapEntry(int itemIndex)
{
    local BTClient_VRI.MapVoteItem mapEntry;

    if (bLocalMaps) {
        return LocalMaps[MapVoteData[itemIndex]];
    }
    if (VRI != none) {
        BTClient_VRI(VRI).GetMapVoteItem(MapVoteData[itemIndex], mapEntry);
    }
    return mapEntry;
}

// Ugly copy from parent, to add additional column rendering style.
function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local float CellLeft, CellWidth, oldClipX, trophySize;
    local GUIStyles DrawStyle;
    local string timeTxt, recordsCountTxt, mapRatingTxt, holderTxt, hoursTxt;
    local eMenuState oldState;
    local BTClient_VRI.MapVoteItem mapEntry;
    local int decimalPos;
    local Texture trophyIcon;
    local Color tierTint, oldTierColor;

    mapEntry = GetMapEntry(SortData[i].SortItem);
    if (mapEntry.MapName == "") {
        return;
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
    if (bSelected) {
        class'BTStaticUtils'.static.DrawSelectionAccent(C, X, Y, H);
    }

    // Draw the selection border
    DrawStyle = Style;

    oldState = MenuState;
    if( !mapEntry.bEnabled )
        MenuState = MSAT_Disabled;
    else
        MenuState = MSAT_Blurry;

    C.DrawColor = #0xFFFFFFFF;
    GetCellLeftWidth( 0, CellLeft, CellWidth );
    CellLeft += 5;
    CellWidth -= 5;
    if ((mapEntry.Flags & class'BTClient_VRI'.default.MVF_DailyTrophy) != 0 && CellWidth >= 30.0 && H > 2.0) {
        trophyIcon = Texture'DossierTrophiesIcon';
        trophySize = FMin(16.0, H - 2.0);
        CellWidth -= trophySize + 6.0;
        C.Style = 5;
        C.DrawColor = #0xFFFFFFFF;
        C.SetPos(CellLeft + CellWidth + 2.0, Y + (H - trophySize)*0.5);
        C.DrawTile(trophyIcon, trophySize, trophySize, 0, 0, trophyIcon.USize, trophyIcon.VSize);
        C.Style = 1;
    }
    DrawStyle.FontColors[0] = GetColumnColor( 0 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        mapEntry.MapName, FontScale );

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 1 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        recordsCountTxt, FontScale );

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 2 );
    DrawMapTime(C, DrawStyle, CellLeft, Y, CellWidth, H, timeTxt,
        (mapEntry.Flags & class'BTClient_VRI'.default.MVF_PersonalBest) != 0,
        (mapEntry.Flags & class'BTClient_VRI'.default.MVF_Checkpoint) != 0, mapEntry.MedalMask);

    GetCellLeftWidth( 3, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 3 );
    oldClipX = C.ClipX;
    C.ClipX = FMin(oldClipX, CellLeft + FMax(0.0, CellWidth - 6.0));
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
        GetCellLeftWidth(6, CellLeft, CellWidth);
        DrawStyle.FontColors[0] = GetColumnColor(6);
        DrawStyle.DrawText(C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Right,
            string(mapEntry.Sequence), FontScale);
    }

    DrawStyle.FontColors[0] = DrawStyle.default.FontColors[0];
    MenuState = oldState;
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
    byte medalMask)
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
            class'BTStaticUtils'.static.DrawRecordMedals(
                C, medalMask, X + W + 2.0, Y + 2.0, medalWidth, H - 4.0,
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
        C.SetPos(checkpointX, Y + (H - iconSize)*0.5);
        C.DrawColor = timeColor;
        C.Style = 5;
        C.DrawTile(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);
        C.Style = 1;
    }
    if (bHasPersonalBest && iconSize > 0.0) {
        C.SetPos(X + W - iconSize - 4.0, Y + (H - iconSize)*0.5);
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

function string GetSortString( int i )
{
    local BTClient_VRI.MapVoteItem mapEntry;

    mapEntry = GetMapEntry(i);
    switch( SortColumn )
    {
        // MapRating
        case 5:
            return MyPadLeft(string(Max(0, int(mapEntry.Tier*100.0))), 12, "0");

        case 0:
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
            return MyPadLeft(string(mapEntry.Sequence), 8, "0");
    }

    return MyPadLeft(string(i), 4, "0");
}

final function LoadLocalList(array<BTClient_VRI.MapVoteItem> maps)
{
    LocalMaps = maps;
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
            AddMapRow(i);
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

    VRI = voteRI;
    OnDrawItem = DrawItem;
    bReset = bReset || voteIndices.Length < LoadedSourceCount;
    if (bReset) {
        Clear();
        LoadedSourceCount = 0;
    } else if (bRefreshCachedItems && SortColumn != 0) {
        for (i = 0; i < MapVoteData.Length; ++i) {
            UpdatedItem(i);
        }
    }

    previousItemCount = ItemCount;
    filter = Locs(filter);
    for (i = LoadedSourceCount; i < voteIndices.Length; ++i) {
        if (voteRI.GetMapVoteItem(voteIndices[i], mapEntry)) {
            mapName = Locs(mapEntry.MapName);
            if (filter == "" || InStr(mapName, filter) >= 0 || MatchesFilter(mapName, filter)) {
                AddMapRow(voteIndices[i]);
            }
        }
    }
    LoadedSourceCount = voteIndices.Length;

    if (ItemCount != previousItemCount || (bRefreshCachedItems && SortColumn != 0)) {
        SortList();
        return true;
    }
    return bReset;
}

private function AddMapRow(int mapIndex)
{
    MapVoteData[MapVoteData.Length] = mapIndex;
    AddedItem();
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
    ColumnHeadingHints(0)="Map name. The trophy marks a daily reward."
    ColumnHeadingHints(1)="Ranked personal bests that players have set."
    ColumnHeadingHints(2)="Best time record on this map."
    ColumnHeadingHints(3)="Best time set by."
    ColumnHeadingHints(5)="Difficulty rating of this map."
    ColumnHeadingHints(6)="Sequence, The number of games that have been played since this map was last played."

    GetItemHeight=InternalGetItemHeight
}
