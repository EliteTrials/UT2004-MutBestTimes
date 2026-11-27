// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_MapVoteMultiColumnList extends MapVoteMultiColumnList;

var private string _CurrentFilter;
var private array<VotingHandler.MapVoteMapList> LocalMaps;
var private bool bLocalMaps;
var private int ModeMapCount;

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
    local VotingHandler.MapVoteMapList mapEntry;

    if (row < 0 || row >= SortData.Length) {
        return "";
    }

    mapEntry = GetMapEntry(SortData[row].SortItem);
    return ParseMapName(mapEntry.MapName);
}

final function int FindMapRow(string mapName)
{
    local int row;

    if (mapName != "") {
        for (row = 0; row < SortData.Length; ++row) {
            if (GetMapNameAtRow(row) ~= mapName) {
                return row;
            }
        }
    }

    return -1;
}

final function int GetSourceMapCount()
{
    if (bLocalMaps) {
        return LocalMaps.Length;
    }
    return ModeMapCount;
}

function int GetSelectedMapIndex()
{
    if (Index < 0 || Index >= SortData.Length) {
        return -1;
    }
    return super.GetSelectedMapIndex();
}

private function VotingHandler.MapVoteMapList GetMapEntry(int itemIndex)
{
    local VotingHandler.MapVoteMapList mapEntry;

    if (bLocalMaps) {
        return LocalMaps[MapVoteData[itemIndex]];
    }
    if (VRI != none) {
        return VRI.MapList[MapVoteData[itemIndex]];
    }
    return mapEntry;
}

final static function string ParseMapName(string mapName)
{
	local int idx;

	idx = InStr(mapName, "$$");
    if( idx != -1 )
    {
    	return Left(mapName, idx);
    }
    return mapName;
}

final static function string ParseMapNameData(
    string mapName,
    out string timeString,
    out string recordsCount,
    out string mapRating,
    out string recordHolder,
    optional out float recordTime,
    optional out byte personalBest,
    optional out byte checkpoint,
    optional out byte dailyTrophy)
{
    local int i, holderPos, decimalPos;
    local string data;
    local array<string> props, prop;

    personalBest = 0;
    checkpoint = 0;
    dailyTrophy = 0;
    i = InStr(mapName, "$$");
    if( i != -1 )
    {
        data = Mid(mapName, i + 2);
        mapName = Left(mapName, i);
        holderPos = InStr(data, " P:");
        if (holderPos != -1) {
            // The record holder is the final field and may contain spaces or colons.
            recordHolder = Mid(data, holderPos + 3);
            data = Left(data, holderPos);
        }
        Split(data, " ", props);
        for( i = 0; i < props.Length; ++ i )
        {
            Split(props[i], ":", prop);
            switch( prop[0] )
            {
                case "T":
                    recordTime = float(prop[1]);
                    timeString = class'BTClient_Interaction'.static.FormatTime(recordTime);
                    break;

                case "N":
                    recordsCount = prop[1];
                    break;

                case "B":
                    personalBest = byte(prop[1] == "1");
                    break;

                case "C":
                    checkpoint = byte(prop[1] == "1");
                    break;

                case "D":
                    dailyTrophy = byte(prop[1] == "1");
                    break;

                case "R":
                    mapRating = prop[1];
                    decimalPos = InStr(mapRating, ".");
                    if (decimalPos != -1) {
                        mapRating = Left(mapRating, decimalPos + 3);
                    }
                    break;

                case "P":
                    recordHolder = prop[1];
                    break;
            }
        }
    }
    return mapName;
}

// Ugly copy from parent, to add additional column rendering style.
function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local float CellLeft, CellWidth, recordTime, oldClipX;
    local GUIStyles DrawStyle;
    local string mapTxt, timeTxt, recordsCountTxt, mapRatingTxt, holderTxt, hoursTxt;
    local eMenuState oldState;
    local VotingHandler.MapVoteMapList mapEntry;
    local byte personalBest, checkpoint, dailyTrophy;
    local float trophySize;
    local Texture trophyIcon;

    mapEntry = GetMapEntry(SortData[i].SortItem);
    if (mapEntry.MapName == "") {
        return;
    }

    mapTxt = ParseMapNameData(mapEntry.MapName, timeTxt, recordsCountTxt, mapRatingTxt, holderTxt, recordTime,
        personalBest, checkpoint, dailyTrophy);
    hoursTxt = string(mapEntry.PlayCount/100)$"h";
    if (recordsCountTxt == "") {
        hoursTxt = "-";
        recordsCountTxt = "-";
    } else if (mapEntry.PlayCount > 0 && mapEntry.PlayCount < 100) {
        hoursTxt = "<1h";
    }
    if (holderTxt == "") {
        holderTxt = "-";
    }
    if (float(mapRatingTxt) <= 0) {
        mapRatingTxt = "-";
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
    DrawStyle.FontColors[0] = GetColumnColor( 0 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        hoursTxt, FontScale );

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    if (dailyTrophy != 0 && CellWidth >= 30.0 && H > 2.0) {
        trophyIcon = Texture'DossierTrophiesIcon';
        trophySize = FMin(16.0, H - 2.0);
        CellWidth -= trophySize + 6.0;
        C.Style = 5;
        C.DrawColor = #0xFFFFFFFF;
        C.SetPos(CellLeft + CellWidth + 2.0, Y + (H - trophySize)*0.5);
        C.DrawTile(trophyIcon, trophySize, trophySize, 0, 0, trophyIcon.USize, trophyIcon.VSize);
        C.Style = 1;
    }
    DrawStyle.FontColors[0] = GetColumnColor( 1 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        mapTxt, FontScale );

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 2 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        recordsCountTxt, FontScale );

    GetCellLeftWidth( 3, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 3 );
    DrawMapTime(C, DrawStyle, CellLeft, Y, CellWidth, H, timeTxt, personalBest != 0, checkpoint != 0);

    GetCellLeftWidth( 4, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 4 );
    oldClipX = C.ClipX;
    C.ClipX = FMin(oldClipX, CellLeft + FMax(0.0, CellWidth - 6.0));
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Left,
        holderTxt, FontScale );
    C.ClipX = oldClipX;

    GetCellLeftWidth( 5, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 5 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        mapRatingTxt, FontScale );

    if (!bLocalMaps) {
        GetCellLeftWidth(6, CellLeft, CellWidth);
        DrawStyle.FontColors[0] = GetColumnColor(6);
        DrawStyle.DrawText(C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Right, string(mapEntry.Sequence), FontScale);
    }

    DrawStyle.FontColors[0] = DrawStyle.default.FontColors[0];
    MenuState = oldState;
}

private function DrawMapTime(Canvas C, GUIStyles drawStyle, float X, float Y, float W, float H,
    string timeText, bool bHasPersonalBest, bool bCheckpoint)
{
    local float textWidth, textHeight, availableWidth, iconSize, checkpointX;
    local Color timeColor;

    if (W <= 0.0) {
        return;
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

    timeColor = GetColumnColor(3);
    if (bCheckpoint) {
        timeColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    }
    if (timeText != "") {
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, textWidth, textHeight);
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
    if (column == 0 || column == 2 || column == 5 || column == 6) {
        return #0x9AAFC1FF;
    }

    switch( column )
    {
        case 0:
            return #0x666666FF;

        case 1:
            return #0xFFFFFFFF;

        case 2:
            return #0x666666FF;

        case 3:
            return #0xCCCCAAFF;

        case 4:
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
    local string mapTxt, timeTxt, recordsCountTxt, mapRatingTxt, holderTxt;
    local VotingHandler.MapVoteMapList mapEntry;
    local float recordTime;

    mapEntry = GetMapEntry(i);
    mapTxt = ParseMapNameData(mapEntry.MapName, timeTxt, recordsCountTxt, mapRatingTxt, holderTxt, recordTime);
    switch( SortColumn )
    {
        // MapRating
        case 5:
            return MyPadLeft(string(int(float(mapRatingTxt)*100.0)), 12, "0");

        case 1:
            return Caps(mapTxt);

        case 3:
            if (timeTxt == "") {
                return "";
            }
            return MyPadLeft(string(int(recordTime*100.0)), 12, "0");

        case 4:
            return Caps(class'GUIComponent'.static.StripColorCodes(holderTxt));

        case 0:
            return MyPadLeft(string(mapEntry.PlayCount), 12, "0");

        case 2:
            return MyPadLeft(recordsCountTxt, 4, "0");

        case 6:
            return MyPadLeft(string(mapEntry.Sequence), 8, "0");
    }

    return MyPadLeft(string(i), 4, "0");
}

delegate OnFilterVotingList( GUIComponent sender, string filter, int gameTypeIndex );

final function LoadLocalList(array<VotingHandler.MapVoteMapList> maps)
{
    LocalMaps = maps;
    bLocalMaps = true;
    ColumnHeadings.Length = 6;
    ColumnHeadingHints.Length = 6;
    InitColumnPerc.Length = 6;
    InitColumnPerc[0] = 0.08;
    InitColumnPerc[1] = 0.375;
    InitColumnPerc[2] = 0.115;
    InitColumnPerc[3] = 0.135;
    InitColumnPerc[4] = 0.225;
    InitColumnPerc[5] = 0.07;
    ColumnHeadings[3] = "Best Time";
    ColumnHeadingHints[0] = "Play time saved in this installation.";
    ColumnHeadingHints[2] = "Saved records across the map and its trial levels.";
    ColumnHeadingHints[3] = "Best saved map time. The checkpoint icon marks a checkpoint run. The checkmark indicates your personal best on the map or one of its trials.";
    SortColumn = 1;
    SortDescending = false;
    OnDrawItem = DrawItem;
}

function InternalOnFilterVotingList( GUIComponent sender, string filter, int gameTypeIndex )
{
    local int i;

    _CurrentFilter = filter;
    Clear();
    if (bLocalMaps) {
        filter = Caps(filter);
        for (i = 0; i < LocalMaps.Length; ++i) {
            if (InStr(Caps(ParseMapName(LocalMaps[i].MapName)), filter) != -1 || filter == "") {
                AddMapRow(i);
            }
        }
    } else {
        LoadList(VRI, gameTypeIndex);
    }
    SortList();
}

final function AddMapRow(int mapIndex)
{
    MapVoteData[MapVoteData.Length] = mapIndex;
    AddedItem();
}

// Copy from parent, to add filtering of map names.
function LoadList(VotingReplicationInfo LoadVRI, int GameTypeIndex)
{
    local int m;

    VRI = LoadVRI;
    ModeMapCount = 0;
    for (m = 0; m < VRI.MapList.Length; ++m) {
        AddOnlineMap(m, GameTypeIndex);
    }
    OnDrawItem  = DrawItem;
}

final function AddOnlineMap(int mapIndex, int modeIndex)
{
    local string mapName, filter;

    if (VRI == none || modeIndex < 0 || modeIndex >= VRI.GameConfig.Length
        || mapIndex < 0 || mapIndex >= VRI.MapList.Length) {
        return;
    }

    mapName = Locs(ParseMapName(VRI.MapList[mapIndex].MapName));
    filter = Locs(_CurrentFilter);
    if (!MatchesVotingMode(mapName, VRI.GameConfig[modeIndex].Prefix)) {
        return;
    }
    ++ModeMapCount;
    if (filter == "" || InStr(mapName, filter) != -1 || MatchesFilter(mapName, filter)) {
        AddMapRow(mapIndex);
    }
}

final static function bool MatchesVotingMode(string mapName, string prefixes)
{
    local array<string> prefixList;
    local int i;

    mapName = Locs(mapName);
    Split(Locs(prefixes), ",", prefixList);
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

    InitColumnPerc(0)=0.085
    InitColumnPerc(1)=0.325
    InitColumnPerc(2)=0.095
    InitColumnPerc(3)=0.155
    InitColumnPerc(4)=0.19
    InitColumnPerc(5)=0.075
    InitColumnPerc(6)=0.075

    ColumnHeadings(0)="Hours"
    ColumnHeadings(1)="Map Name"
    ColumnHeadings(2)="Ranked"
    ColumnHeadings(3)="Best Time"
    ColumnHeadings(4)="Set By"
	ColumnHeadings(5)="Tier"
    ColumnHeadings(6)="Seq"

	ColumnHeadingHints(0)="Number of hours this map has been played for."
    ColumnHeadingHints(1)="Map name. The trophy marks a daily reward."
    ColumnHeadingHints(2)="Ranked personal bests that players have set."
    ColumnHeadingHints(3)="Best time record on this map."
    ColumnHeadingHints(4)="Best time set by."
    ColumnHeadingHints(5)="Difficulty rating of this map."
    ColumnHeadingHints(6)="Sequence, The number of games that have been played since this map was last played."

    OnFilterVotingList=InternalOnFilterVotingList
    GetItemHeight=InternalGetItemHeight
}
