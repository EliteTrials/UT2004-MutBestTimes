// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecentRecordsList extends GUIMultiColumnList
    dependson(BTClient_ClientReplication);

struct sVisibleRecord
{
    var int SourceIndex, Sequence;
    var string DateText;
    var Texture CountryFlag;
    var bool bCountryFlagResolved;
    var float CountryFlagLeft, CountryFlagRight;
    var float MedalLeft, MedalRight;
    var float GhostLeft, GhostRight;
    var float CheckpointLeft, CheckpointRight;
};

var private BTClient_ClientReplication Client;
var private array<sVisibleRecord> VisibleRecords;
var private bool bTopOnly;
var private int LastDateTextMinute;
var private int HoveredItemIndex;
var private float HoverStartedAt;
var private GUIToolTip RecordIconToolTip;

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent(MyController, MyOwner);
    HoveredItemIndex = -1;
    SetTooltip(RecordIconToolTip);
}

final function SetSource(BTClient_ClientReplication source)
{
    Client = source;
    RefreshRows();
}

final function SetTopOnly(bool bEnabled)
{
    bTopOnly = bEnabled;
    InitColumnPerc[0] = default.InitColumnPerc[0];
    InitColumnPerc[2] = default.InitColumnPerc[2];
    if (bTopOnly) {
        InitColumnPerc[2] += InitColumnPerc[0];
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

    UpdateDateText(true);
    SetIndex(selectedRow);
    SetTopItem(topRow);
}

final function bool GetSelectedRecord(out BTClient_ClientReplication.sRecentRecordRow row)
{
    local int sourceIndex, itemIndex;

    itemIndex = CurrentListId();
    if (Client == none || itemIndex < 0 || itemIndex >= VisibleRecords.Length) {
        return false;
    }

    sourceIndex = VisibleRecords[itemIndex].SourceIndex;
    if (sourceIndex < 0 || sourceIndex >= Client.RecentRecordRows.Length) {
        return false;
    }

    row = Client.RecentRecordRows[sourceIndex];
    return true;
}

private function UpdateDateText(bool bForce)
{
    local int i, sourceIndex, referenceTimestamp, currentMinute;
    local string exactDate;
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (Client == none) {
        return;
    }
    currentMinute = int(Client.Level.TimeSeconds) / 60;
    if (!bForce) {
        if (currentMinute == LastDateTextMinute) {
            return;
        }
    }

    referenceTimestamp = Client.GetRecentRecordsReferenceTimestamp();
    for (i = 0; i < VisibleRecords.Length; ++i) {
        sourceIndex = VisibleRecords[i].SourceIndex;
        if (sourceIndex < 0 || sourceIndex >= Client.RecentRecordRows.Length) {
            continue;
        }

        row = Client.RecentRecordRows[sourceIndex];
        exactDate = "-";
        if (row.RecordedAt != 0) {
            exactDate = class'BTClient_Interaction'.static.UnixDateToString(row.RecordedAt);
        }
        VisibleRecords[i].DateText = class'BTUnixTime'.static.FormatRecentDate(
            row.RecordedAt, referenceTimestamp, exactDate);
    }
    LastDateTextMinute = currentMinute;
}

private function bool UpdateRecentDateText(Canvas C)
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
    UpdateDateText(false);
    return false;
}

private function string GetHoveredRecordIconHint()
{
    local int itemIndex, sourceIndex;
    local sVisibleRecord visibleRow;
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (!IsInClientBounds() || Client == none) {
        return "";
    }

    itemIndex = CalculateIndex(true);
    if (itemIndex < 0 || itemIndex >= VisibleRecords.Length) {
        return "";
    }
    sourceIndex = VisibleRecords[itemIndex].SourceIndex;
    if (sourceIndex < 0 || sourceIndex >= Client.RecentRecordRows.Length) {
        return "";
    }
    visibleRow = VisibleRecords[itemIndex];
    row = Client.RecentRecordRows[sourceIndex];

    if (visibleRow.CountryFlagRight > visibleRow.CountryFlagLeft
        && Controller.MouseX >= visibleRow.CountryFlagLeft
        && Controller.MouseX <= visibleRow.CountryFlagRight) {
        return "Country: " $ row.CountryCode;
    }
    if (visibleRow.MedalRight > visibleRow.MedalLeft
        && Controller.MouseX >= visibleRow.MedalLeft
        && Controller.MouseX <= visibleRow.MedalRight) {
        return class'BTStaticUtils'.static.GetRecordMedalHint(row.MedalMask);
    }
    if (visibleRow.CheckpointRight > visibleRow.CheckpointLeft
        && Controller.MouseX >= visibleRow.CheckpointLeft
        && Controller.MouseX <= visibleRow.CheckpointRight) {
        return "Time set using a checkpoint";
    }
    if (visibleRow.GhostRight > visibleRow.GhostLeft
        && Controller.MouseX >= visibleRow.GhostLeft
        && Controller.MouseX <= visibleRow.GhostRight) {
        return "Ghost replay available";
    }

    return "";
}

private function GUIToolTip BeginRecordIconTooltip()
{
    local string tooltipText;

    tooltipText = GetHoveredRecordIconHint();
    if (tooltipText == "") {
        return none;
    }

    SetToolTipText(tooltipText);
    return ToolTip.EnterArea();
}

private function bool UpdateRecordIconTooltip(GUIComponent sender)
{
    local string tooltipText;

    tooltipText = GetHoveredRecordIconHint();
    if (tooltipText == "") {
        if (Controller.MouseOver == ToolTip) {
            ToolTip.LeaveArea();
        }
    } else if (Controller.MouseOver != ToolTip || ToolTip.Text != tooltipText) {
        SetToolTipText(tooltipText);
        Controller.MouseOver = ToolTip.EnterArea();
    }

    return false;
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
    local float timeRight, iconsRight, iconRoom, indicatorSize, indicatorWidth, medalWidth;
    local bool bGhost, bCheckpoint;
    local float oldClipX, flagWidth, flagHeight, hoverAge, bracketStretch;
    local float medalLeft, checkpointSize, ghostLeft;
    local byte hoverAlpha;
    local bool bHovered;
    local string timeText;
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
    VisibleRecords[item].CountryFlagLeft = -1.0;
    VisibleRecords[item].CountryFlagRight = -1.0;
    VisibleRecords[item].MedalLeft = -1.0;
    VisibleRecords[item].MedalRight = -1.0;
    VisibleRecords[item].GhostLeft = -1.0;
    VisibleRecords[item].GhostRight = -1.0;
    VisibleRecords[item].CheckpointLeft = -1.0;
    VisibleRecords[item].CheckpointRight = -1.0;
    bHovered = item == HoveredItemIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - HoverStartedAt;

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
    if (bHovered) {
        hoverAlpha = byte(100.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge));
        class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(
            C, x, y + 1.0, width, height - 2.0, hoverAlpha);
    }
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(
            C, x, y + 1.0, width, height - 2.0, bracketStretch);
    }

    timeColor = #0xCCCCAAFF;
    if (row.Rank == 1) {
        timeColor = class'BTStaticUtils'.default.RacingBestTimeColor;
    }
    if (!bTopOnly) {
        DrawTextCell(C, 0, y, height, string(row.Rank), timeColor);
    }
    DrawTextCell(C, 1, y, height, class'BTStaticUtils'.static.FormatMapRating(row.Rating), #0xBBD3E7FF);
    DrawTextCell(C, 2, y, height, row.MapName, class'HUD'.default.WhiteColor);

    GetCellLeftWidth(3, cellX, cellWidth);
    if (cellWidth > 12.0) {
        timeText = class'BTClient_Interaction'.static.FormatTimeCompact(row.RecordTime);
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, timeWidth, timeHeight);
        timeRight = cellX + cellWidth - 6.0;
        iconsRight = timeRight;
        iconRoom = FMax(0.0, cellWidth - 18.0 - timeWidth);
        bGhost = (row.Flags & 0x08) != 0;
        bCheckpoint = (row.Flags & 0x01) != 0;
        indicatorSize = FMin(timeHeight, height*0.7);
        if (bGhost || bCheckpoint) {
            indicatorWidth = indicatorSize*(float(bGhost) + 1.25*float(bCheckpoint)) + 5.0*float(bGhost && bCheckpoint);
            if (indicatorWidth > iconRoom) {
                indicatorWidth = 0.0;
            }
        }
        if (row.MedalMask != 0) {
            medalWidth = FMin(class'BTStaticUtils'.static.GetCompactMedalWidth(row.MedalMask, height - 2.0),
                FMin(cellWidth*0.4, iconRoom - indicatorWidth));
            if (medalWidth >= 8.0) {
                medalLeft = iconsRight - medalWidth;
                VisibleRecords[item].MedalLeft = medalLeft;
                VisibleRecords[item].MedalRight = iconsRight;
                class'BTStaticUtils'.static.DrawRecordMedals(C, row.MedalMask, medalLeft,
                    y + 1.0, medalWidth, height - 2.0, class'HUD'.default.WhiteColor, 0, true);
                iconsRight -= medalWidth + 3.0;
            }
        }
        if (indicatorWidth > 0) {
            checkpointSize = indicatorSize*1.25;
            if (bGhost) {
                ghostLeft = iconsRight - indicatorSize - (checkpointSize + 5.0)*float(bCheckpoint);
                VisibleRecords[item].GhostLeft = ghostLeft;
                VisibleRecords[item].GhostRight = ghostLeft + indicatorSize;
            }
            if (bCheckpoint) {
                VisibleRecords[item].CheckpointLeft = iconsRight - checkpointSize;
                VisibleRecords[item].CheckpointRight = iconsRight;
            }
            class'BTStaticUtils'.static.DrawRecordIndicators(
                C, iconsRight, y + (height - indicatorSize)*0.5, indicatorSize, bGhost, bCheckpoint);
            iconsRight -= indicatorWidth + 3.0;
        }
        if (bCheckpoint) {
            timeColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        }
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(C, cellX + 6.0,
            y + (height - timeHeight)*0.5, timeText, timeColor, iconsRight - cellX - 6.0);
        // Older positive deltas measured the gap to the lead rather than an improvement.
        if (row.TimeDelta < 0.0) {
            class'BTClient_Interaction'.static.DrawMenuRecordTimeDelta(
                C, cellX + 6.0 + timeWidth, iconsRight, y, height, row.TimeDelta);
        }
    }

    GetCellLeftWidth(4, cellX, cellWidth);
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
            VisibleRecords[item].CountryFlagLeft = cellX;
            VisibleRecords[item].CountryFlagRight = cellX + flagWidth;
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

    DrawTextCell(C, 5, y, height, VisibleRecords[item].DateText, #0xBBD3E7FF);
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
    ColumnHeadings(1)="Rating"
    ColumnHeadings(2)="Map"
    ColumnHeadings(3)="Time"
    ColumnHeadings(4)="Set By"
    ColumnHeadings(5)="Date"
    InitColumnPerc(0)=0.055
    InitColumnPerc(1)=0.085
    InitColumnPerc(2)=0.245
    InitColumnPerc(3)=0.220
    InitColumnPerc(4)=0.210
    InitColumnPerc(5)=0.185
    OnPreDraw=UpdateRecentDateText
    OnDrawItem=DrawRecordRow
    GetItemHeight=MeasureRow
    LastDateTextMinute=-1
    HoveredItemIndex=-1

    Begin Object Class=GUIToolTip Name=oRecordIconToolTip
        bMultiLine=true
    End Object
    RecordIconToolTip=oRecordIconToolTip
    OnBeginTooltip=BeginRecordIconTooltip
    OnHover=UpdateRecordIconTooltip
}
