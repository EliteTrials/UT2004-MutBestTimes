// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordRankingsMultiColumnList extends GUIMultiColumnList;

var array<BTGUI_RecordRankingsReplicationInfo.sRecordRank> Ranks;

var transient BTClient_ClientReplication CRI;
var private BTClient_Config RecordDisplayConfig;
var private GUIToolTip RecordIconToolTip;
var protected transient bool
    bItemIsSelected,
    bItemIsOwner,
    bItemIsClientSpawn,
    bItemIsUnRanked,
    bItemHasStar,
    bItemhasGhost,
    bItemHasPersonalTime;

function Free()
{
    super.Free();
    CRI = none;
    RecordDisplayConfig = none;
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
    SetTooltip(RecordIconToolTip);
}

private function string GetHoveredRecordIconHint()
{
    local BTGUI_RecordRankingsReplicationInfo recordsPRI;
    local BTClient_ClientReplication myCRI;
    local int rowIndex, sortItem, flags, medals;
    local float cellLeft, cellWidth, iconRight, iconLeft, smallIconSize, largeIconSize;
    local float medalWidth, checkpointSize, flagWidth, flagHeight;
    local string countryCode;

    if (!IsInClientBounds()) {
        return "";
    }

    myCRI = CRI;
    if (myCRI == none) {
        myCRI = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    }
    if (myCRI == none || myCRI.RecordsPRI == none) {
        return "";
    }

    rowIndex = CalculateIndex(true);
    if (rowIndex < 0 || rowIndex >= SortData.Length) {
        return "";
    }

    sortItem = SortData[rowIndex].SortItem;
    recordsPRI = myCRI.RecordsPRI;
    if (sortItem < 0 || sortItem >= recordsPRI.RecordRanks.Length) {
        return "";
    }

    if (recordsPRI.RecordRanks[sortItem].Points == -MaxInt) {
        GetCellLeftWidth(1, cellLeft, cellWidth);
        if (Controller.MouseX >= cellLeft && Controller.MouseX < cellLeft + cellWidth) {
            if (recordsPRI.RatingStatus != "") {
                return recordsPRI.RatingStatus;
            }
            if (recordsPRI.RecordsSource == "Levels" && myCRI.MRI != none
                && recordsPRI.RecordRanks[sortItem].Other1 < myCRI.MRI.MapRatingMinRecords) {
                return "Rating and medals unlock at" @ myCRI.MRI.MapRatingMinRecords @ "records on eligible trials.";
            }
            return "Rating unavailable. See Rating & Medals below.";
        }
    }

    countryCode = recordsPRI.RecordRanks[sortItem].CountryCode;
    if (countryCode != "") {
        GetCellLeftWidth(2, cellLeft, cellWidth);
        flagHeight = FMax(0.0, ItemHeight - 8);
        class'BTClient_CountryFlags'.static.GetCountryFlagSize(flagHeight, flagWidth, flagHeight);
        if (Controller.MouseX >= cellLeft && Controller.MouseX <= cellLeft + flagWidth) {
            return "Country: "$countryCode;
        }
    }

    GetCellLeftWidth(3, cellLeft, cellWidth);
    iconRight = cellLeft + cellWidth - 2;
    smallIconSize = FMax(0.0, ItemHeight - 8);
    largeIconSize = FMax(0.0, ItemHeight - 2);
    flags = recordsPRI.RecordRanks[sortItem].Flags;
    medals = recordsPRI.RecordRanks[sortItem].MedalMask;
    if ((flags & 0x04) != 0) {
        medals = medals | class'BTClient_Resources'.default.MedalStarMask;
    }

    if (medals != 0) {
        medalWidth = FMin(cellWidth*0.46,
            class'BTStaticUtils'.static.GetCompactMedalWidth(medals, FMax(0.0, ItemHeight - 4)));
        iconLeft = iconRight - medalWidth;
        if (Controller.MouseX >= iconLeft && Controller.MouseX <= iconRight) {
            return GetRecordMedalHint(medals);
        }
        iconRight -= medalWidth;
    }

    if ((flags & 0x10) != 0) {
        iconLeft = iconRight - smallIconSize;
        if (Controller.MouseX >= iconLeft && Controller.MouseX <= iconRight) {
            if (recordsPRI.RecordRanks[sortItem].PlayerId == myCRI.PlayerId) {
                return "This is your record on this map";
            }
            return "You have a personal time on this map";
        }
        iconRight -= largeIconSize + 2;
    }
    if ((flags & 0x01) != 0) {
        checkpointSize = smallIconSize*1.25;
        iconLeft = iconRight - checkpointSize;
        if (Controller.MouseX >= iconLeft && Controller.MouseX <= iconRight) {
            return "Time set using a checkpoint";
        }
        if ((flags & 0x08) != 0) {
            iconRight -= checkpointSize + 5;
        }
    }
    if ((flags & 0x08) != 0) {
        iconLeft = iconRight - smallIconSize;
        if (Controller.MouseX >= iconLeft && Controller.MouseX <= iconRight) {
            return "Ghost replay available";
        }
    }

    return "";
}

private function string GetRecordMedalHint(int mask)
{
    local int i;
    local string hint, medalName;

    for (i = 0; i < 8; ++i) {
        if ((mask & (1 << i)) == 0) {
            continue;
        }

        switch (i) {
            case 0: medalName = "Sapphire"; break;
            case 1: medalName = "Iron"; break;
            case 2: medalName = "Copper"; break;
            case 3: medalName = "Bronze"; break;
            case 4: medalName = "Silver"; break;
            case 5: medalName = "Gold"; break;
            case 6: medalName = "Dev"; break;
            case 7: medalName = "Fastest record on this map"; break;
        }

        if (i < 7) {
            medalName = medalName@"medal";
        }
        if (hint != "") {
            hint $= ", ";
        }
        hint $= medalName;
    }

    if (hint != "") {
        return "Record awards: "$hint;
    }
    return "";
}

private function GUIToolTip BeginRecordIconTooltip()
{
    local string hint;

    hint = GetHoveredRecordIconHint();
    if (hint == "") {
        return none;
    }

    SetToolTipText(hint);
    return ToolTip.EnterArea();
}

private function bool UpdateRecordIconTooltip(GUIComponent sender)
{
    local string hint;

    hint = GetHoveredRecordIconHint();
    if (hint == "") {
        if (Controller.MouseOver == ToolTip) {
            ToolTip.LeaveArea();
        }
    } else if (Controller.MouseOver != ToolTip || ToolTip.Text != hint) {
        SetToolTipText(hint);
        Controller.MouseOver = ToolTip.EnterArea();
    }

    return false;
}

event InitializeColumns(Canvas C)
{
    if (ActualWidth() <= 0.0) {
        bInit = true;
        return;
    }

    super.InitializeColumns(C);
}

function DrawItem(Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local float CellLeft, CellWidth, deltaTime, deltaWidth, timeWidth, reservedIconWidth;
    local float oldClipX, medalWidth;
    local GUIStyles DrawStyle;
    local float xl, yl;
    local string timeText, deltaText;
    local Color timeColor;
    local BTGUI_RecordRankingsReplicationInfo recordsPRI;
    local int sortItem, medals;

    if( CRI == none )
    {
        CRI = class'BTClient_ClientReplication'.static.GetRep( PlayerOwner() );
    }

    // Not yet replicated?
    if( CRI == none || CRI.RecordsPRI == none )
    {
        return;
    }

    if (RecordDisplayConfig == none) {
        RecordDisplayConfig = class'BTClient_Config'.static.FindSavedData();
    }
    recordsPRI = CRI.RecordsPRI;
    sortItem = SortData[i].SortItem;
    bItemIsSelected = bSelected;
    bItemIsOwner = (recordsPRI.RecordRanks[sortItem].RankId == 0
        && recordsPRI.RecordRanks[sortItem].PlayerId == CRI.PlayerId)
        // Active level?
        || (CRI.PlayingLevel != none
        && recordsPRI.RecordRanks[sortItem].RankId != 0
        && recordsPRI.RecordRanks[sortItem].RankId - 1 == CRI.PlayingLevel.MapIndex
    );
    bItemIsClientSpawn = (recordsPRI.RecordRanks[sortItem].Flags & 0x01/**RFLAG_CP*/) != 0;
    bItemIsUnRanked = (recordsPRI.RecordRanks[sortItem].Flags & 0x02/**RFLAG_UNRANKED*/) != 0;
    bItemHasStar = (recordsPRI.RecordRanks[sortItem].Flags & 0x04/**RFLAG_STAR*/) != 0;
    bItemhasGhost = (recordsPRI.RecordRanks[sortItem].Flags & 0x08/**RFLAG_GHOST*/) != 0;
    bItemHasPersonalTime = (recordsPRI.RecordRanks[sortItem].Flags & 0x10/**RFLAG_HAS_PERSONAL_TIME*/) != 0;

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
    else if( bItemIsUnRanked )
    {
        C.DrawColor = #0x4E0E0382;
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
    if (bSelected) {
        class'BTStaticUtils'.static.DrawSelectionAccent(C, X, Y, H);
    }

    MenuState = MSAT_Blurry;
    DrawStyle = Style;
    GetCellLeftWidth( 0, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 0 );
    DrawStyle.DrawText(C, MenuState, CellLeft + 5, Y, FMax(0, CellWidth - 5), H, TXTA_Left,
		Eval( recordsPRI.RecordRanks[sortItem].RankId == 0, sortItem + 1, recordsPRI.RecordRanks[sortItem].RankId ), FontScale );

    GetCellLeftWidth( 1, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 1 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, CellWidth, H, TXTA_Left,
        Eval( recordsPRI.RecordRanks[sortItem].Points == -MaxInt, "N/A", recordsPRI.RecordRanks[sortItem].Points ), FontScale );

    GetCellLeftWidth( 2, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 2 );

    if( recordsPRI.RecordRanks[sortItem].CountryCode != "" )
    {
        DrawStyle.TextSize( C, MenuState, "M", xl, yl, FontScale );
        class'BTClient_CountryFlags'.static.GetCountryFlagSize(yl, xl, yl);
        C.DrawColor = class'HUD'.default.WhiteColor;
        if( recordsPRI.RecordRanks[sortItem].CountryFlag == none )
        {
            recordsPRI.RecordRanks[sortItem].CountryFlag
                = class'BTClient_CountryFlags'.static.LoadCountryFlag(recordsPRI.RecordRanks[sortItem].CountryCode);
        }
        if( recordsPRI.RecordRanks[sortItem].CountryFlag != none )
        {
            C.SetPos( CellLeft, Y + H*0.5 - yl*0.5 );
            C.DrawTile( recordsPRI.RecordRanks[sortItem].CountryFlag, xl, yl, 0, 0, 128, 96 );
        }
        else
        {
            DrawStyle.DrawText( C, MenuState, CellLeft, Y, 32, H, TXTA_Left,
                recordsPRI.RecordRanks[sortItem].CountryCode, FontScale );
        }
        CellLeft += xl + 8;
        CellWidth -= xl + 8;
    }
    oldClipX = C.ClipX;
    C.ClipX = FMin(oldClipX, CellLeft + FMax(0.0, CellWidth - 6.0));
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Left,
        recordsPRI.RecordRanks[sortItem].Name, FontScale );
    C.ClipX = oldClipX;

    GetCellLeftWidth( 3, CellLeft, CellWidth );
    timeColor = GetColumnColor(3);
    if (bItemHasStar && !bItemIsClientSpawn) {
        timeColor = class'BTStaticUtils'.default.RacingBestTimeColor;
    }
    reservedIconWidth = 0;
    if (bItemHasPersonalTime) {
        reservedIconWidth += H + 2;
    }
    if (bItemIsClientSpawn || bItemhasGhost) {
        reservedIconWidth += H + 2;
        if (bItemIsClientSpawn && bItemhasGhost) {
            reservedIconWidth += 5;
        }
    }

    medals = recordsPRI.RecordRanks[sortItem].MedalMask;
    if (bItemHasStar) {
        medals = medals | class'BTClient_Resources'.default.MedalStarMask;
    }
    if (medals != 0) {
        medalWidth = FMin(CellWidth*0.46, class'BTStaticUtils'.static.GetCompactMedalWidth(medals, H - 2));
    }

    timeWidth = FMax(0, CellWidth - reservedIconWidth - medalWidth - 2);
    timeText = class'BTClient_Interaction'.static.FormatTimeCompact(recordsPRI.RecordRanks[sortItem].Time);
    class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, xl, yl);
    if (timeWidth > 0) {
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
            C,
            CellLeft,
            Y + (H - yl)*0.5,
            timeText,
            timeColor,
            timeWidth
        );
    }

    if (recordsPRI.RecordsSource == "Map") {
        if (sortItem > 0 && (RecordDisplayConfig.bShowRecordDeltas || recordsPRI.RecordRanks[sortItem].PlayerId == CRI.PlayerId)) {
            deltaTime = recordsPRI.RecordRanks[sortItem].Time - recordsPRI.RecordRanks[0].Time;
            if (deltaTime > 0) {
                deltaText = "(+"$class'BTClient_Interaction'.static.FormatTimeCompact(deltaTime, true)$")";
                deltaWidth = timeWidth - xl - 4;
                if (deltaWidth > 0) {
                    class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
                        C,
                        CellLeft + xl + 4,
                        Y + (H - yl)*0.5,
                        deltaText,
                        class'BTStaticUtils'.default.RecordDeltaSlowerColor,
                        deltaWidth
                    );
                }
            }
        } else if (sortItem == 0 && recordsPRI.RecordRanks.Length > 1) {
            deltaTime = recordsPRI.RecordRanks[1].Time - recordsPRI.RecordRanks[0].Time;
            if (deltaTime > 0) {
                deltaText = "(-"$class'BTClient_Interaction'.static.FormatTimeCompact(deltaTime, true)$")";
                deltaWidth = timeWidth - xl - 4;
                if (deltaWidth > 0) {
                    class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
                        C,
                        CellLeft + xl + 4,
                        Y + (H - yl)*0.5,
                        deltaText,
                        class'BTStaticUtils'.default.RecordDeltaFasterColor,
                        deltaWidth
                    );
                }
            }
        }
    }

    if (medalWidth > 0) {
        class'BTStaticUtils'.static.DrawRecordMedals(
            C,
            medals,
            CellLeft + CellWidth - medalWidth - 2,
            Y + 1,
            medalWidth,
            H - 2,
            class'HUD'.default.WhiteColor,
            0,
            true);
        CellLeft -= medalWidth;
    }

    if( bItemHasPersonalTime )
    {
        DrawStyle.TextSize( C, MenuState, "T", xl, yl, FontScale );

        xl = yl;
        C.SetPos( CellLeft + (CellWidth - xl) - 2/**cellspacing*/, Y + H*0.5 - yl*0.5 );
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTile( Texture'PersonalRecordIcon', xl, yl, 0, 0, 64, 64 );
        C.Style = 1;

        // Shifts the next icon.
        CellLeft -= H + 2;
    }

    if (bItemhasGhost || bItemIsClientSpawn) {
        DrawStyle.TextSize(C, MenuState, "T", xl, yl, FontScale);
        class'BTStaticUtils'.static.DrawRecordIndicators(
            C,
            CellLeft + CellWidth - 2,
            Y + (H - yl)*0.5,
            yl,
            bItemhasGhost,
            bItemIsClientSpawn);
    }

    GetCellLeftWidth( 4, CellLeft, CellWidth );
    DrawStyle.FontColors[0] = GetColumnColor( 4 );
    DrawStyle.DrawText( C, MenuState, CellLeft, Y, FMax(0.0, CellWidth - 6.0), H, TXTA_Right,
        class'BTClient_Interaction'.static.UnixDateToString( recordsPRI.RecordRanks[sortItem].Date ), FontScale );

    DrawStyle.FontColors[0] = DrawStyle.default.FontColors[0];
}

function Color GetColumnColor( int column )
{
    if( (column != 3 || !bItemIsClientSpawn) )
    {
        if( bItemIsSelected )
        {
            return #0xFFFFFFFF;
        }

        if( bItemIsOwner )
        {
            return #0xFFFF00FF;
        }
    }

    switch( column )
    {
        case 0:
            return #0x666666FF;

        case 1:
            return #0xCCCCC0FF;

        case 2:
            return #0xFFFFFFFF;

        case 3:
            if( bItemIsClientSpawn )
            {
                return Class'BTClient_Resources'.default.CheckpointDiscColor;
            }
            return #0xCCCCAAFF;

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

function string GetSortString( int i )
{
    // Not yet replicated?
    if( CRI == none || CRI.RecordsPRI == none )
    {
        return MyPadLeft(i, 10, "0");
    }

    switch( SortColumn )
    {
        case 0:
            return Eval(
                CRI.RecordsPRI.RecordRanks[i].RankId == 0,
                MyPadLeft(i + 1, 10, "0"),
                MyPadLeft(CRI.RecordsPRI.RecordRanks[i].RankId, 10, "0")
            );

        // Note: Always sort rating by the received index, assuming that this index represents rating on the server's side.
        case 1:
            return MyPadLeft(i, 10, "0");

        case 2:
            return CRI.RecordsPRI.RecordRanks[i].Name;

        case 3:
            return class'BTStaticUtils'.static.GetRecordTimeSortKey(CRI.RecordsPRI.RecordRanks[i].Time);

        case 4:
            return MyPadLeft(class'BTUnixTime'.static.GetUnixDay(CRI.RecordsPRI.RecordRanks[i].Date), 8, "0");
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
    SortColumn=3
    SortDescending=false
    ExpandLastColumn=true
    InitColumnPerc(0)=0.080
    InitColumnPerc(1)=0.125
    InitColumnPerc(2)=0.315
    InitColumnPerc(3)=0.300
    InitColumnPerc(4)=0.17
    ColumnHeadingHints(0)="Position on the map for this time; Rank 1 is the fastest."
    ColumnHeadingHints(1)="Ratings compare times on ranked maps. For eligibility and medal rules, see Rating & Medals below."
    ColumnHeadingHints(2)="Name"
    ColumnHeadingHints(3)="Record time. Icons: ghost = replay available; disc = checkpoint used; medals = awards earned on a ranked map; check = your record on this map."
    ColumnHeadingHints(4)="The date when the player set this record time, shown as day abbreviated-month year."

    OnDrawItem=DrawItem
    GetItemHeight=InternalGetItemHeight

    Begin Object Class=GUIToolTip Name=oRecordIconToolTip
        bMultiLine=true
    End Object
    RecordIconToolTip=oRecordIconToolTip
    OnBeginTooltip=BeginRecordIconTooltip
    OnHover=UpdateRecordIconTooltip
}
