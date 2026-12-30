// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerRankingsMultiColumnList extends GUIMultiColumnList;

struct sPlayerIconBounds
{
    var float FlagLeft, FlagRight, ChangeLeft, ChangeRight;
};

var BTGUI_PlayerRankingsReplicationInfo Rankings;
var private array<sPlayerIconBounds> PlayerIconBounds;

// Which rankings replication actor this GUIList should represent.
var byte RanksId;

var protected transient bool
    bItemIsSelected,
    bItemIsOwner;
var private int HoveredItemIndex;
var private float HoverStartedAt;
var private GUIToolTip PlayerIconToolTip;

private final function int DisplayedRank(int index)
{
    while (index > 0 && Rankings.PlayerRanks[index - 1].Points == Rankings.PlayerRanks[index].Points) {
        --index;
    }
    return index + 1;
}

function Free()
{
    Rankings = none;
    PlayerIconBounds.Length = 0;
    super.Free();
}

function float InternalGetItemHeight( Canvas C )
{
    local float xl, yl;

    Style.TextSize( C, MenuState, "T", xl, yl, FontScale );
    return yl + 8;
}

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent( MyController, MyOwner );
    Style = Controller.GetStyle( "BTHUD", FontScale );
    HoveredItemIndex = -1;
    SetTooltip(PlayerIconToolTip);
}

private function bool UpdateItemHover(Canvas C)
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

private function string GetHoveredPlayerIconHint()
{
    local int rowIndex, sortItem;
    local float ratingChange;

    if (!IsInClientBounds() || Rankings == none) {
        return "";
    }

    rowIndex = CalculateIndex(true);
    if (rowIndex < 0 || rowIndex >= SortData.Length) {
        return "";
    }
    sortItem = SortData[rowIndex].SortItem;
    if (sortItem < 0 || sortItem >= Rankings.PlayerRanks.Length) {
        return "";
    }

    if (rowIndex < PlayerIconBounds.Length
        && PlayerIconBounds[rowIndex].FlagRight > PlayerIconBounds[rowIndex].FlagLeft
        && Controller.MouseX >= PlayerIconBounds[rowIndex].FlagLeft
        && Controller.MouseX <= PlayerIconBounds[rowIndex].FlagRight) {
        return "Country: " $ Rankings.PlayerRanks[sortItem].CountryCode;
    }

    if (rowIndex >= PlayerIconBounds.Length
        || PlayerIconBounds[rowIndex].ChangeRight <= PlayerIconBounds[rowIndex].ChangeLeft
        || Controller.MouseX < PlayerIconBounds[rowIndex].ChangeLeft
        || Controller.MouseX > PlayerIconBounds[rowIndex].ChangeRight) {
        return "";
    }
    ratingChange = Rankings.PlayerRanks[sortItem].PointsChange;
    if (ratingChange == 0.0) {
        return "";
    }

    return Eval(ratingChange > 0.0, "Rating increased by +", "Rating decreased by -")
        $ FormatPointsChange(ratingChange);
}

private function GUIToolTip BeginPlayerIconTooltip()
{
    local string tooltipText;

    tooltipText = GetHoveredPlayerIconHint();
    if (tooltipText == "") {
        return none;
    }

    SetToolTipText(tooltipText);
    return ToolTip.EnterArea();
}

private function bool UpdatePlayerIconTooltip(GUIComponent sender)
{
    local string tooltipText;

    tooltipText = GetHoveredPlayerIconHint();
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

function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local int boundsIndex;
    local int sortItem;
    local float xl, yl, arrowSize, arrowWidth, changeWidth, changeHeight;
    local float CellLeft, CellWidth;
    local float value;
    local float ratingWidth, ratingHeight, changeX, medalWidth;
    local float starSize, starWidth, starTextWidth, starTextHeight;
    local float hoverAge, bracketStretch;
    local GUIStyles DrawStyle;
    local Color changeColor, oldColor;
    local string changeText;
    local Texture changeIcon, starIcon;
    local byte oldStyle;
    local bool bHovered;

    sortItem = SortData[i].SortItem;
    if (i >= PlayerIconBounds.Length) {
        boundsIndex = PlayerIconBounds.Length;
        PlayerIconBounds.Length = i + 1;
        while (boundsIndex <= i) {
            PlayerIconBounds[boundsIndex].FlagLeft = -1.0;
            PlayerIconBounds[boundsIndex].FlagRight = -1.0;
            PlayerIconBounds[boundsIndex].ChangeLeft = -1.0;
            PlayerIconBounds[boundsIndex].ChangeRight = -1.0;
            ++boundsIndex;
        }
    } else {
        PlayerIconBounds[i].FlagLeft = -1.0;
        PlayerIconBounds[i].FlagRight = -1.0;
        PlayerIconBounds[i].ChangeLeft = -1.0;
        PlayerIconBounds[i].ChangeRight = -1.0;
    }
    bItemIsSelected = bSelected;
    bItemIsOwner = Rankings.CRI != none
        && Rankings.PlayerRanks[sortItem].PlayerId == Rankings.CRI.PlayerId;
    bHovered = i == HoveredItemIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - HoverStartedAt;

    Y += 2;
    H -= 2;

    C.Style = 1;
    C.SetPos( X, Y );
    if( bItemIsOwner )
    {
        C.DrawColor = #0x25465BFF;
        if( bSelected )
        {
            C.DrawColor.A = 0x94;
        }
    }
    else if( bSelected )
    {
        C.DrawColor = #0x203A50FF;
    }
    else
    {
        C.DrawColor = #0x10253AFF;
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

    MenuState = MSAT_Blurry;
    DrawStyle = Style;
    GetCellLeftWidth( 0, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 0 );
    DrawStyle.DrawText(C, MenuState, CellLeft + 5, Y, FMax(0, CellWidth - 5), H, TXTA_Left,
        "#"$string(DisplayedRank(sortItem)), FontScale );

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 1 );

    DrawStyle.TextSize( C, MenuState, "M", xl, yl, FontScale );
    if( Rankings.PlayerRanks[sortItem].CountryCode != "" )
    {
        class'BTClient_CountryFlags'.static.GetCountryFlagSize(yl, xl, yl);
        C.DrawColor = class'HUD'.default.WhiteColor;
        if( Rankings.PlayerRanks[sortItem].CountryFlag == none )
        {
            Rankings.PlayerRanks[sortItem].CountryFlag
                = class'BTClient_CountryFlags'.static.LoadCountryFlag(Rankings.PlayerRanks[sortItem].CountryCode);
        }
        if( Rankings.PlayerRanks[sortItem].CountryFlag != none )
        {
            C.SetPos( CellLeft, Y + H*0.5 - yl*0.5 );
            C.DrawTile( Rankings.PlayerRanks[sortItem].CountryFlag, xl, yl, 0, 0, 128, 96 );
            PlayerIconBounds[i].FlagLeft = CellLeft;
            PlayerIconBounds[i].FlagRight = CellLeft + xl;
        }
        else
        {
            DrawStyle.DrawText( C, MenuState, CellLeft, Y, 32, H, TXTA_Left,
                Rankings.PlayerRanks[sortItem].CountryCode, FontScale );
        }
        CellLeft += xl + 8;
        CellWidth -= xl + 8;
    }
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        Rankings.PlayerRanks[sortItem].Name, FontScale );

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 2 );
    value = Rankings.PlayerRanks[sortItem].PointsChange;
    if (value > 0) {
        changeText = FormatPointsChange(value);
        changeColor = #0x6EBE91E6;
        changeIcon = class'BTClient_Resources'.default.RatingChangeDownIcon; // inverted
    } else if (value < 0) {
        changeText = FormatPointsChange(value);
        changeColor = #0xCD7A7EE6;
        changeIcon = class'BTClient_Resources'.default.RatingChangeUpIcon; // inverted
    }

    if (value != 0) {
        DrawStyle.TextSize(C, MenuState, changeText, changeWidth, changeHeight, FNS_Small);
        DrawStyle.TextSize(
            C,
            MenuState,
            string(class'BTGUI_PlayerRankingsReplicationInfo'.static.DisplayRating(Rankings.PlayerRanks[sortItem].Points)),
            ratingWidth,
            ratingHeight,
            FontScale
        );
        arrowSize = FMin(8.0, FMin(changeHeight * 0.75, H * 0.45));
        arrowWidth = arrowSize;
        changeX = CellLeft + ratingWidth + 6 + arrowWidth + 4;
        PlayerIconBounds[i].ChangeLeft = CellLeft + ratingWidth + 6;
        PlayerIconBounds[i].ChangeRight = PlayerIconBounds[i].ChangeLeft + arrowWidth;

        DrawStyle.FontColors[0] = GetColumnColor(2);
        DrawStyle.DrawText(
            C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
            string(class'BTGUI_PlayerRankingsReplicationInfo'.static.DisplayRating(Rankings.PlayerRanks[sortItem].Points)), FontScale
        );

        C.SetPos(CellLeft + ratingWidth + 6, Y + H * 0.5 - arrowSize * 0.5);
        C.DrawColor = changeColor;
        C.DrawTile(changeIcon, arrowWidth, arrowSize, 0, 0, 32, 32);

        DrawStyle.FontColors[0] = changeColor;
        DrawStyle.DrawText(
            C, MenuState, changeX, Y, FMax(0, CellWidth - (changeX - CellLeft)), H, TXTA_Left,
            changeText, FNS_Small
        );
    } else {
        DrawStyle.DrawText(
            C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
            string(class'BTGUI_PlayerRankingsReplicationInfo'.static.DisplayRating(Rankings.PlayerRanks[sortItem].Points)), FontScale
        );
    }

    GetCellLeftWidth( 3, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 3 );
    DrawStyle.TextSize(C, MenuState, string(Rankings.PlayerRanks[sortItem].Stars),
        starTextWidth, starTextHeight, FontScale);
    starSize = FMin(H - 2.0, (CellWidth - starTextWidth - 10.0)*75.0/116.0);
    if (starSize >= 10.0) {
        starWidth = starSize*116.0/75.0;
        oldStyle = C.Style;
        oldColor = C.DrawColor;
        C.Style = 5;
        C.DrawColor = class'HUD'.default.WhiteColor;
        starIcon = Texture'TopRecordIcon';
        C.SetPos(CellLeft + CellWidth - starWidth - 3.0, Y + (H - starSize)*0.5);
        C.DrawTile(starIcon, starWidth, starSize, 6, 27, 116, 75);
        C.Style = oldStyle;
        C.DrawColor = oldColor;
        CellWidth -= starWidth + 6.0;
    }
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        string(Rankings.PlayerRanks[sortItem].Stars), FontScale );

    GetCellLeftWidth(4, CellLeft, CellWidth);
    if (Rankings.PlayerRanks[sortItem].MedalMask != 0) {
        DrawStyle.TextSize(C, MenuState, string(Rankings.PlayerRanks[sortItem].MedalCount), xl, yl, FontScale);
        medalWidth = FMin(CellWidth - xl - 10.0, (H - 2.0)*2.0);
        if (medalWidth > 0.0) {
            CellWidth -= medalWidth + 6.0;
            class'BTStaticUtils'.static.DrawRecordMedals(C, Rankings.PlayerRanks[sortItem].MedalMask,
                CellLeft + CellWidth, Y + 1.0, medalWidth, H - 2.0, class'HUD'.default.WhiteColor);
        }
    }
    DrawStyle.FontColors[0] = GetColumnColor( 4 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        string(Rankings.PlayerRanks[sortItem].MedalCount), FontScale );

    DrawStyle.FontColors[0] = DrawStyle.default.FontColors[0];

    // C.DrawColor = Lighten( C.DrawColor, 50F );
}

function Color GetColumnColor( int column )
{
    if( bItemIsSelected )
    {
        return #0xFFFFFFFF;
    }

    if( bItemIsOwner )
    {
        return #0xFFFF00FF;
    }

    switch( column )
    {
        case 0:
            return #0x666666FF;

        case 2:
            return #0xCCCCC0FF;

        case 1:
            return #0xFFFFFFFF;

        case 3:
            return #0xAAAAAAFF;

        case 4:
            return #0xAAAAAAFF;
    }
    return #0xFFFFFFFF;
}

static function string MyPadLeft( coerce string Src, byte StrLen, optional string PadStr )
{
    if ( PadStr == "" )
        PadStr = " ";

    while ( Len(Src) < StrLen )
        Src = PadStr $ Src;

    return src;
}

static function string FormatPointsChange(float value)
{
    local float absoluteValue;
    local int wholePart, decimalPart;
    local string formattedValue;

    absoluteValue = value;
    if (absoluteValue < 0) {
        absoluteValue = -absoluteValue;
    }

    wholePart = int(absoluteValue);
    decimalPart = int((absoluteValue - wholePart) * 100 + 0.5);
    if (decimalPart >= 100) {
        ++wholePart;
        decimalPart = 0;
    }

    formattedValue = string(wholePart) $ "." $ MyPadLeft(decimalPart, 2, "0");
    return formattedValue;
}

function string GetSortString( int i )
{
    switch( SortColumn )
    {
        case 0:
        case 2:
            return MyPadLeft(i, 10, "0");

        case 1:
            return Rankings.PlayerRanks[i].Name;

        case 3:
            return MyPadLeft(Rankings.PlayerRanks[i].Stars, 10, "0");

        case 4:
            return MyPadLeft(Rankings.PlayerRanks[i].MedalCount, 10, "0");
    }
    return MyPadLeft(i, 10, "0");
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
	StyleName="BTMultiColumnList"
    SelectedStyleName="BTListSelection"
    SelectedBKColor=(R=255,G=255,B=255,A=255)

    bSorted=true
    SortColumn=2
    SortDescending=false
    ExpandLastColumn=true
    InitColumnPerc(0)=0.08
    InitColumnPerc(1)=0.39
    InitColumnPerc(2)=0.27
    InitColumnPerc(3)=0.12
    InitColumnPerc(4)=0.14
    ColumnHeadingHints(0)="The player's rank; Calculated by the player's performance (ELO)."
    ColumnHeadingHints(1)="Player name."
    ColumnHeadingHints(2)="Performance Rating. A players rating is determined by your best performance on competitive maps that are rated by comparison to other performers."
    ColumnHeadingHints(3)="Stars are the amount of top records a player has, i.e. #1 time."
    ColumnHeadingHints(4)="Shows the medal tier with the highest weighted count across all maps. Higher tiers win ties."

    OnDrawItem=DrawItem
    GetItemHeight=InternalGetItemHeight
    OnPreDraw=UpdateItemHover
    HoveredItemIndex=-1

    Begin Object Class=GUIToolTip Name=oPlayerIconToolTip
        bMultiLine=true
    End Object
    PlayerIconToolTip=oPlayerIconToolTip
    OnBeginTooltip=BeginPlayerIconTooltip
    OnHover=UpdatePlayerIconTooltip
}
