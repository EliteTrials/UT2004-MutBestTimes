// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_QueryDataPanel extends GUIPanel;

enum EFormating
{
    F_Default,
    F_Numeric,
    F_Bool,
    F_Date,
    F_Time,
    F_Hours,
    F_Rating,
    F_RatingChange
};

var() editconstarray array<struct sMetaDataRow{
    var() localized string Caption;
    var() name Bind;
    var() EFormating Format;
    var transient string Value;
}> DataRows;

var automated GUIMultiColumnListBox RowsListBox;

delegate OnQueryRequest( string newQuery );
delegate OnQueryPlayerRecords(string playerId);
delegate OnQueryMapRecords(string mapId);

event Free()
{
    super.Free();
    RowsListBox.List.Clear();
    OnQueryRequest = none;
    OnQueryPlayerRecords = none;
    OnQueryMapRecords = none;
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
    super.InitComponent( myController, myOwner );
    RowsListBox.List.SortColumn = -1;
    RowsListBox.List.OnDrawItem = InternalOnDrawRow;
    RowsListBox.List.GetItemHeight = InternalGetRowHeight;
    CreateDataRows();

    RowsListBox.Style = Controller.GetStyle( "BTHUD", FontScale );
    class'BTStaticUtils'.static.ApplyCompactScrollBars(self, myController);
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    if (DataRows.Length > 0) {
        LayoutRows(C, ActualHeight());
    }

    return false;
}

protected function float LayoutRows(Canvas C, float availableHeight)
{
    local float rowsHeight;

    rowsHeight = FMin(availableHeight, InternalGetRowHeight(C) * DataRows.Length + 3);
    RowsListBox.SetPosition(ActualLeft(), ActualTop(), ActualWidth(), rowsHeight, true);
    return rowsHeight;
}

private function CreateDataRows()
{
    local int i;

    for( i = 0; i < DataRows.Length; ++ i )
    {
        RowsListBox.List.AddedItem( i );
    }
}

// function bool InternalOnDraw( Canvas C )
// {
//     C.SetPos( ActualLeft(), ActualTop() );
//     C.DrawColor = class'BTClient_Config'.static.FindSavedData().CTable;
//     C.DrawTile( Texture'BTScoreBoardBG', ActualWidth(), ActualHeight(), 0, 0, 256, 256 );
//     return false;
// }

function float InternalGetRowHeight(Canvas C)
{
    local float xl, yl;

    RowsListBox.List.Style.TextSize(C, MSAT_Blurry, "T", xl, yl, RowsListBox.List.FontScale);
    return yl + 8;
}

function InternalOnDrawRow( Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending )
{
    local float CellLeft, CellWidth, valueWidth, valueHeight;
    local byte oldStyle;
    local Color oldDrawColor, separatorColor;
    local GUIStyles DrawStyle;
    local string caption;

    Y += 2;
    H -= 2;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.Style = 1;

    class'BTStaticUtils'.static.DrawDetailsRow(C, i, X, Y, W, H, bSelected, true);

    MenuState = MSAT_Blurry;
    DrawStyle = RowsListBox.List.Style;
    RowsListBox.List.GetCellLeftWidth(0, CellLeft, CellWidth);
    caption = DataRows[i].Caption;
    if (InStr(caption, class'BTStaticUtils'.default.PersonalBestLabel) >= 0) {
        DrawStyle.TextSize(C, MSAT_Blurry, caption, valueWidth, valueHeight, RowsListBox.List.FontScale);
        if (valueWidth > CellWidth - 20) {
            caption = Repl(caption, class'BTStaticUtils'.default.PersonalBestLabel,
                class'BTStaticUtils'.default.CompactPersonalBestLabel, true);
        }
    }
    DrawStyle.DrawText(
        C, MSAT_Blurry, CellLeft + 10, Y, CellWidth - 20, H, TXTA_Left,
        caption,
        RowsListBox.List.FontScale
    );

    RowsListBox.List.GetCellLeftWidth( 1, CellLeft, CellWidth );
    separatorColor.R = 27;
    separatorColor.G = 62;
    separatorColor.B = 84;
    separatorColor.A = 255;
    C.DrawColor = separatorColor;
    C.SetPos(CellLeft, Y + 4);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H - 8, 0, 0, 1, 1);
    if (DataRows[i].Format == F_Time && DataRows[i].Value != "N/A")
    {
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, DataRows[i].Value, valueWidth, valueHeight);
        valueWidth = FMin(valueWidth, CellWidth - 20);
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
            C,
            CellLeft + CellWidth - 10 - valueWidth,
            Y + (H - valueHeight)*0.5,
            DataRows[i].Value,
            DrawStyle.FontColors[0],
            valueWidth
        );
    }
    else
    {
        DrawStyle.DrawText(
            C, MSAT_Blurry, CellLeft + 8, Y, CellWidth - 18, H, TXTA_Right,
            DataRows[i].Value,
            RowsListBox.List.FontScale
        );
    }

    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
}

private function string FormatRating(float rating, bool bShowSign)
{
    local int roundedValue, wholePart, hundredths;
    local string prefix, fraction;

    roundedValue = int(Abs(rating)*100 + 0.5);
    wholePart = roundedValue/100;
    hundredths = roundedValue - wholePart*100;
    if (hundredths < 10) {
        fraction = "0"$string(hundredths);
    } else {
        fraction = string(hundredths);
    }

    if (roundedValue > 0) {
        if (rating < 0) {
            prefix = "-";
        } else if (bShowSign) {
            prefix = "+";
        }
    }

    return prefix$string(wholePart)$"."$fraction;
}

final protected function string Formatize( coerce string value, EFormating format )
{
    switch( format )
    {
        case F_Default:
            if( value == "" )
                return "N/A";
            return value;

        case F_Bool:
            return Eval(bool(value), "Yes", "No");

        case F_Numeric:
            if( value == "" )
                return "N/A";
            return value;

        case F_Date:
            if( int(value) == 0 )
                return "N/A";
            return class'BTClient_Interaction'.static.CompactDateToString( int(value) );

        case F_Time:
            if (value == "" || float(value) <= 0) {
                return "N/A";
            }
            return class'BTClient_Interaction'.static.FormatTimeCompact( float(value) );

        case F_Hours:
            return int(value)$"h";

        case F_Rating:
        case F_RatingChange:
            if (value == "") {
                return "N/A";
            }
            return FormatRating(float(value), format == F_RatingChange);
    }
    return value;
}

final protected function string Format( coerce string value )
{
    if( value == "" || float(value) == 0.00 )
        return "N/A";
    return value;
}

function ApplyData( BTQueryDataReplicationInfo queryRI )
{
    local int i;

    for( i = 0; i < DataRows.Length; ++ i )
    {
        if( DataRows[i].Bind != '' )
        {
            DataRows[i].Value = Formatize( queryRI.GetPropertyText( string(DataRows[i].Bind) ), DataRows[i].Format );
        }
        else
        {
            DataRows[i].Value = Formatize( DataRows[i].Value, DataRows[i].Format );
        }
    }
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout

    Begin Object Class=GUIMultiColumnListBox Name=oRowsListBox
        WinTop=0.01
        WinHeight=0.98
        WinWidth=0.98
        WinLeft=0.01
        StyleName="BTMultiColumnList"
        SelectedStyleName="BTListSelection"
        bDisplayHeader=false
        bVisibleWhenEmpty=false
        ColumnHeadings(0)="Key"
        ColumnHeadings(1)="Value"
        HeaderColumnPerc(0)=0.6
        HeaderColumnPerc(1)=0.4
    End Object
    RowsListBox=oRowsListBox
}
