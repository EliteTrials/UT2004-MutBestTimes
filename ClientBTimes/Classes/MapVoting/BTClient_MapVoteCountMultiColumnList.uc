class BTClient_MapVoteCountMultiColumnList extends MapVoteCountMultiColumnList;

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent( MyController, MyOwner );
    Style = Controller.GetStyle( "BTHUD", FontScale );
}

function string GetSelectedMapName()
{
    if (VRI != none && Index >= 0 && Index < SortData.Length) {
        return VRI.GetMapNameString(GetSelectedMapIndex());
    }
    return "";
}

function float InternalGetItemHeight( Canvas C )
{
    local float xl, yl;

    Style.TextSize( C, MenuState, "T", xl, yl, FontScale );
    return yl + 8;
}

function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local float CellLeft, CellWidth;
    local GUIStyles DrawStyle;
    local VotingHandler.MapVoteScore score;
    local string mapName;

    if (VRI == none) {
        return;
    }
    score = VRI.MapVoteCount[SortData[i].SortItem];
    mapName = VRI.GetMapNameString(score.MapIndex);
    if (mapName == "") {
        mapName = "Loading map...";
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

    MenuState = MSAT_Blurry;
    DrawStyle = Style;
    GetCellLeftWidth( 0, CellLeft, CellWidth );
    DrawStyle.DrawText( C, MenuState, CellLeft + 5, Y, CellWidth - 10, H, TXTA_Left,
        GetModeName(score.GameConfigIndex), FontScale);

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth - 4, H, TXTA_Left,
        mapName, FontScale);

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth - 6, H, TXTA_Right,
        string(score.VoteCount), FontScale);
}

private function string GetModeName(int gameIndex)
{
    if (gameIndex >= 0 && gameIndex < VRI.GameConfig.Length) {
        return VRI.GameConfig[gameIndex].GameName;
    }
    return "";
}

function string GetSortString(int i)
{
    local string columnData[3];
    local VotingHandler.MapVoteScore score;

    score = VRI.MapVoteCount[i];
    columnData[0] = Left(Caps(GetModeName(score.GameConfigIndex)), 15);
    columnData[1] = Left(Caps(VRI.GetMapNameString(score.MapIndex)), 20);
    columnData[2] = Right("0000" $ score.VoteCount, 4);

    return columnData[SortColumn] $ columnData[PrevSortColumn];
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
	StyleName="BTMultiColumnList"
    SelectedStyleName="BTListSelection"
    SelectedBKColor=(R=255,G=255,B=255,A=255)
    ColumnHeadings(0)="Mode"
    ColumnHeadings(1)="Map"
    GetItemHeight=InternalGetItemHeight
}
