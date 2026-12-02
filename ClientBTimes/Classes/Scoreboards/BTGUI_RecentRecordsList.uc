// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecentRecordsList extends GUIMultiColumnList
    dependson(BTClient_ClientReplication);

struct sVisibleRecord
{
    var int SourceIndex, Sequence;
    var Texture CountryFlag;
    var bool bCountryFlagResolved;
};

var private BTClient_ClientReplication Client;
var private array<sVisibleRecord> VisibleRecords;
var private bool bTopOnly;

final function SetSource(BTClient_ClientReplication source)
{
    Client = source;
    RefreshRows();
}

final function SetTopOnly(bool bEnabled)
{
    bTopOnly = bEnabled;
    InitColumnPerc[0] = default.InitColumnPerc[0];
    InitColumnPerc[1] = default.InitColumnPerc[1];
    if (bTopOnly) {
        InitColumnPerc[1] += InitColumnPerc[0];
        InitColumnPerc[0] = 0.0;
    }
    bInit = true;
    SetIndex(-1);
    SetTopItem(0);
    RefreshRows();
}

final function RefreshRows()
{
    local int i, rowIndex, topSequence, selectedSequence, topRow, selectedRow;

    topRow = Top;
    selectedRow = -1;
    if (Top > 0 && Top < VisibleRecords.Length) {
        topSequence = VisibleRecords[Top].Sequence;
    }
    if (Index >= 0 && Index < VisibleRecords.Length) {
        selectedSequence = VisibleRecords[Index].Sequence;
    }

    VisibleRecords.Length = 0;
    if (Client != none) {
        for (i = 0; i < Client.RecentRecordRows.Length; ++i) {
            if (bTopOnly && Client.RecentRecordRows[i].Rank != 1) {
                continue;
            }

            rowIndex = VisibleRecords.Length;
            VisibleRecords.Length = rowIndex + 1;
            VisibleRecords[rowIndex].SourceIndex = i;
            VisibleRecords[rowIndex].Sequence = Client.RecentRecordRows[i].Sequence;
            if (topSequence != 0 && VisibleRecords[rowIndex].Sequence == topSequence) {
                topRow = rowIndex;
            }
            if (selectedSequence != 0 && VisibleRecords[rowIndex].Sequence == selectedSequence) {
                selectedRow = rowIndex;
            }
        }
    }

    // The unsorted list indexes the visible rows directly.
    if (ItemCount > VisibleRecords.Length) {
        Clear();
    }
    for (i = ItemCount; i < VisibleRecords.Length; ++i) {
        AddedItem(i);
    }

    SetIndex(selectedRow);
    SetTopItem(topRow);
}

private function float MeasureRow(Canvas C)
{
    local float width, height;

    Style.TextSize(C, MSAT_Blurry, "T", width, height, FontScale);
    return height + 8.0;
}

private function DrawTextCell(Canvas C, int column, float y, float height, string caption, Color tint)
{
    local float x, width, previousClipX;
    local Color previousColor;

    GetCellLeftWidth(column, x, width);
    if (width <= 12.0) {
        return;
    }

    previousClipX = C.ClipX;
    previousColor = Style.FontColors[0];
    C.ClipX = FMin(previousClipX, x + width - 6.0);
    Style.FontColors[0] = tint;
    Style.DrawText(C, MSAT_Blurry, x + 6.0, y, width - 12.0, height, TXTA_Left, caption, FontScale);
    Style.FontColors[0] = previousColor;
    C.ClipX = previousClipX;
}

private function DrawRecordRow(
    Canvas C,
    int item,
    float x,
    float y,
    float width,
    float height,
    bool bSelected,
    bool bPending)
{
    local int sourceIndex;
    local float cellX, cellWidth, timeWidth, timeHeight;
    local float oldClipX, flagWidth, flagHeight;
    local string timeText, tierText;
    local Color timeColor;
    local Texture flag;
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (Client == none || item < 0 || item >= VisibleRecords.Length) {
        return;
    }
    sourceIndex = VisibleRecords[item].SourceIndex;
    if (sourceIndex >= Client.RecentRecordRows.Length) {
        return;
    }
    row = Client.RecentRecordRows[sourceIndex];

    C.Style = 5;
    C.SetPos(x, y + 1.0);
    C.DrawColor = #0x10253AFF;
    if (bSelected) {
        C.DrawColor = #0x20465BFF;
    } else if ((item & 1) != 0) {
        C.DrawColor = #0x132D43FF;
    }
    C.DrawTile(Texture'BTScoreBoardBG', width, height - 2.0, 0, 0, 256, 256);
    C.Style = 1;
    if (bSelected) {
        class'BTStaticUtils'.static.DrawSelectionAccent(C, x, y + 1.0, height - 2.0);
    }

    timeColor = #0xCCCCAAFF;
    if (row.Rank == 1) {
        timeColor = class'BTStaticUtils'.default.RacingBestTimeColor;
    }
    if (!bTopOnly) {
        DrawTextCell(C, 0, y, height, string(row.Rank), timeColor);
    }
    DrawTextCell(C, 1, y, height, row.MapName, class'HUD'.default.WhiteColor);

    GetCellLeftWidth(2, cellX, cellWidth);
    if (cellWidth > 12.0) {
        timeText = class'BTClient_Interaction'.static.FormatTimeCompact(row.RecordTime);
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, timeWidth, timeHeight);
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(C, cellX + 6.0,
            y + (height - timeHeight)*0.5, timeText, timeColor, cellWidth - 12.0);
    }

    GetCellLeftWidth(3, cellX, cellWidth);
    cellX += 6.0;
    cellWidth -= 12.0;
    if (row.CountryCode != "" && cellWidth > 40.0) {
        if (!VisibleRecords[item].bCountryFlagResolved) {
            VisibleRecords[item].bCountryFlagResolved = true;
            VisibleRecords[item].CountryFlag = class'BTClient_CountryFlags'.static.LoadCountryFlag(row.CountryCode);
        }
        flag = VisibleRecords[item].CountryFlag;
        if (flag != none) {
            Style.TextSize(C, MSAT_Blurry, "M", flagWidth, flagHeight, FontScale);
            class'BTClient_CountryFlags'.static.GetCountryFlagSize(flagHeight, flagWidth, flagHeight);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.SetPos(cellX, y + (height - flagHeight)*0.5);
            C.DrawTile(flag, flagWidth, flagHeight, 0, 0, flag.USize, flag.VSize);
            cellX += flagWidth + 5.0;
            cellWidth -= flagWidth + 5.0;
        }
    }
    if (cellWidth > 0.0) {
        oldClipX = C.ClipX;
        C.ClipX = FMin(oldClipX, cellX + cellWidth);
        Style.DrawText(C, MSAT_Blurry, cellX, y, cellWidth, height, TXTA_Left, row.PlayerName, FontScale);
        C.ClipX = oldClipX;
    }

    tierText = "-";
    if (row.Tier > 0.0) {
        tierText = string(row.Tier);
        tierText = Left(tierText, InStr(tierText, ".") + 3);
    }
    DrawTextCell(C, 4, y, height, tierText, #0xBBD3E7FF);
    if (row.RecordedAt != 0) {
        DrawTextCell(C, 5, y, height, class'BTClient_Interaction'.static.UnixDateToString(row.RecordedAt), #0xBBD3E7FF);
    } else {
        DrawTextCell(C, 5, y, height, "-", #0xBBD3E7FF);
    }
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    StyleName="BTHUD"
    SelectedStyleName="BTListSelection"
    bVisibleWhenEmpty=true
    bInitializeList=false
    bSorted=false
    SortColumn=-1
    ExpandLastColumn=true

    ColumnHeadings(0)="#"
    ColumnHeadings(1)="Map Name"
    ColumnHeadings(2)="Time"
    ColumnHeadings(3)="Set By"
    ColumnHeadings(4)="Tier"
    ColumnHeadings(5)="Date"
    InitColumnPerc(0)=0.075
    InitColumnPerc(1)=0.295
    InitColumnPerc(2)=0.145
    InitColumnPerc(3)=0.250
    InitColumnPerc(4)=0.075
    InitColumnPerc(5)=0.160
    OnDrawItem=DrawRecordRow
    GetItemHeight=MeasureRow
}
