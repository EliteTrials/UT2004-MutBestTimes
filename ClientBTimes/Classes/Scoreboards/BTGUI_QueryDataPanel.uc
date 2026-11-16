class BTGUI_QueryDataPanel extends GUIPanel;

enum EFormating
{
    F_Default,
    F_Numeric,
    F_Bool,
    F_Date,
    F_Time,
    F_Hours
};

var() editconstarray array<struct sMetaDataRow{
    var() localized string Caption;
    var() name Bind;
    var() EFormating Format;
    var transient string Value;
}> DataRows;

var automated GUIMultiColumnListBox RowsListBox;

delegate OnQueryRequest( string newQuery );

event Free()
{
    super.Free();
    RowsListBox.List.Clear();
    OnQueryRequest = none;
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
    super.InitComponent( myController, myOwner );
    RowsListBox.List.SortColumn = -1;
    RowsListBox.List.OnDrawItem = InternalOnDrawRow;
    RowsListBox.List.GetItemHeight = InternalGetRowHeight;
    CreateDataRows();

    RowsListBox.Style = Controller.GetStyle( "BTHUD", FontScale );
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

function float InternalGetRowHeight( Canvas C )
{
    local float xl, yl;

    C.StrLen( "T", xl, yl );
    return yl + 8;
}

function InternalOnDrawRow( Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending )
{
    local float CellLeft, CellWidth;
    local GUIStyles DrawStyle;

    Y += 2;
    H -= 2;

    RowsListBox.List.GetCellLeftWidth( 0, CellLeft, CellWidth );
    C.Style = 1;
    C.SetPos( CellLeft, Y );
    if( bSelected )
    {
        C.DrawColor = RowsListBox.List.SelectedStyle.ImgColors[1];
    }
    else
    {
        C.DrawColor = RowsListBox.List.SelectedStyle.ImgColors[0];
    }
    C.Style = 5;
    C.DrawTile( Texture'BTScoreBoardBG', CellWidth, H, 0, 0, 256, 256 );
    C.Style = 1;

    MenuState = MSAT_Blurry;
    DrawStyle = RowsListBox.List.Style;
    DrawStyle.DrawText(
        C, MSAT_Blurry, CellLeft+2, Y, CellWidth-4, H, TXTA_Left,
        DataRows[i].Caption,
        RowsListBox.List.FontScale
    );

    RowsListBox.List.GetCellLeftWidth( 1, CellLeft, CellWidth );
    C.SetPos( CellLeft, Y );
    C.Style = 5;
    C.DrawColor = DrawStyle.ImgColors[0];
    C.DrawTile( Texture'BTScoreBoardBG', CellWidth, H, 0, 0, 256, 256 );
    C.Style = 1;
    DrawStyle.DrawText(
        C, MSAT_Blurry, CellLeft+2, Y, CellWidth-4, H, TXTA_Right,
        DataRows[i].Value,
        RowsListBox.List.FontScale
    );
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
            if( value == "" || float(value) == 0.00 )
                return "N/A";
            return value;

        case F_Date:
            if( int(value) == 0 )
                return "N/A";
            return class'BTClient_Interaction'.static.CompactDateToString( int(value) );

        case F_Time:
            return class'BTClient_Interaction'.static.FormatTimeCompact( float(value) );

        case F_Hours:
            return int(value)$"h";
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
	// OnDraw=InternalOnDraw

    Begin Object Class=GUIMultiColumnListBox Name=oRowsListBox
        WinTop=0.01
        WinHeight=0.78
        WinWidth=0.98
        WinLeft=0.01
        StyleName="BTMultiColumnList"
        SelectedStyleName="BTListSelection"
        bDisplayHeader=false
        ColumnHeadings(0)="Key"
        ColumnHeadings(1)="Value"
        HeaderColumnPerc(0)=0.5
        HeaderColumnPerc(1)=0.5
    End Object
    RowsListBox=oRowsListBox
}