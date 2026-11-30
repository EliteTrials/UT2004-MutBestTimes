//=============================================================================
// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_LevelItemsListBox extends BTGUI_VertImageListBox;

final function SetGridSize(int columns, int rows)
{
    local int topRow, lastTopRow, selectedRow;

    if (List.NoVisibleCols == columns && List.NoVisibleRows == rows) {
        return;
    }

    List.NoVisibleCols = columns;
    List.NoVisibleRows = rows;
    MyScrollBar.Step = columns;

    lastTopRow = Max(0, (List.ItemCount + columns - 1) / columns - rows);
    topRow = Clamp(List.Top / columns, 0, lastTopRow);
    if (List.Index >= 0) {
        selectedRow = List.Index / columns;
        topRow = Clamp(topRow, Max(0, selectedRow - rows + 1), Min(selectedRow, lastTopRow));
    }
    List.Top = topRow * columns;
}

defaultproperties
{
    CellStyle=Cell_FixedCount
    NoVisibleCols=2
    NoVisibleRows=4
    HorzBorder=8
    VertBorder=8
    bInitializeList=false
    bVisibleWhenEmpty=true
}
