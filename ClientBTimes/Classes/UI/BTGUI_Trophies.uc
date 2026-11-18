// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Trophies extends BTGUI_StatsTab
    dependson(Actor);

#exec obj load file="SkaarjAnims.ukx"

var const Texture TrophyIcon;

var automated GUIButton b_Exchange;
var automated GUIEditBox eb_Amount;
var automated GUILabel TrophyCountLabel;
var automated BTGUI_PreviewCanvas TrophiesBackground, DetailsBackground;
var automated GUIVertImageListBox TrophiesListBox;
var automated GUIImage DetailsImage;
var automated BTGUI_PawnPreviewComponent PawnPreview;

var private int SelectedTrophyIndex, ObservedTrophyCount;
var private string ObservedFirstTrophyTitle, ObservedLastTrophyTitle;

final static preoperator Color #(int rgbInt)
{
    local Color colorValue;

    colorValue.R = rgbInt >> 24;
    colorValue.G = rgbInt >> 16;
    colorValue.B = rgbInt >> 8;
    colorValue.A = rgbInt & 255;
    return colorValue;
}

event Free()
{
    if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
    super.Free();
}

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if (bShow) {
        SetupTrophyPreview();
        if (CRI != none && PlayerOwner().Level.TimeSeconds > 5) {
            RefreshTrophyList();
            LoadData();
        }
    } else if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
}

private function SetupTrophyPreview()
{
    if (PawnPreview == none) {
        return;
    }

    PawnPreview.InitPawn3D();
    if (PawnPreview.Pawn3D != none) {
        PawnPreview.Pawn3D.LinkMesh(SkeletalMesh'SkaarjAnims.Skaarj_Skel');
        PawnPreview.Pawn3D.Skins.Length = 0;
        PawnPreview.Pawn3D.LoopAnim('Idle_Rest', 1.0);
    }
}

function InitComponent( GUIController InController, GUIComponent InOwner )
{
    super.InitComponent( InController, InOwner );
    TrophiesListBox.List.OnDrawItem = InternalOnDrawTrophyItem;
    TrophiesListBox.List.OnChange = InternalOnTrophySelected;
    TrophiesListBox.List.OnPreDraw = InternalOnTrophyListPreDraw;

}

private function LoadData()
{
    PlayerOwner().ConsoleCommand( "Mutate BTClient_RequestTrophies" );
}

private function RefreshTrophyList()
{
    local int i;
    local string firstTitle, lastTitle;

    if (CRI == none || TrophiesListBox == none) {
        return;
    }

    if (CRI.Trophies.Length > 0) {
        firstTitle = CRI.Trophies[0].Title;
        lastTitle = CRI.Trophies[CRI.Trophies.Length - 1].Title;
    }

    if (ObservedTrophyCount == CRI.Trophies.Length
        && ObservedFirstTrophyTitle == firstTitle
        && ObservedLastTrophyTitle == lastTitle) {
        return;
    }

    ObservedTrophyCount = CRI.Trophies.Length;
    ObservedFirstTrophyTitle = firstTitle;
    ObservedLastTrophyTitle = lastTitle;
    SelectedTrophyIndex = 0;
    TrophiesListBox.List.Clear();
    for (i = 0; i < CRI.Trophies.Length; ++i) {
        TrophiesListBox.List.Add(TrophyIcon, i, 0);
    }

    if (CRI.Trophies.Length > 0) {
        TrophiesListBox.List.SetIndex(0);
    }

    if (TrophyCountLabel != none) {
        TrophyCountLabel.Caption = string(CRI.Trophies.Length) @ "TROPHIES EARNED";
    }
}

function bool InternalOnTrophyListPreDraw(Canvas C)
{
    RefreshTrophyList();
    return false;
}

function InternalOnTrophySelected(GUIComponent sender)
{
    local int index;

    if (CRI == none || TrophiesListBox == none) {
        return;
    }

    index = TrophiesListBox.List.GetItem();
    if (index >= 0 && index < CRI.Trophies.Length) {
        SelectedTrophyIndex = index;
        TrophiesListBox.SetHint(CRI.Trophies[index].Title);
    }
}

function InternalOnDrawTrophyItem(Canvas C, int Item, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local GUIVertImageList list;
    local int listIndex, relativeItem;
    local float iconSize, contentX;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor;
    local Font oldFont;
    local string title;

    if (CRI == none || Item < 0 || Item >= CRI.Trophies.Length) {
        return;
    }

    list = TrophiesListBox.List;
    listIndex = list.FindItem(Item);
    relativeItem = listIndex - list.Top;
    if (listIndex == -1 || relativeItem < 0 || relativeItem >= list.NoVisibleRows * list.NoVisibleCols) {
        return;
    }

    X = list.ClientBounds[0] + (relativeItem % list.NoVisibleCols) * list.ItemWidth + list.HorzBorder * 0.5;
    Y = list.ClientBounds[1] + (relativeItem / list.NoVisibleCols) * list.ItemHeight + list.VertBorder * 0.5;
    W = FMin(list.ItemWidth - list.HorzBorder, list.ClientBounds[2] - X);
    H = FMin(list.ItemHeight - list.VertBorder, list.ClientBounds[3] - Y);
    if (W <= 0 || H <= 0) {
        return;
    }

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    oldCenter = C.bCenter;

    C.SetOrigin(int(X), int(Y));
    C.SetClip(W, H);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.SetPos(0, 0);
    C.DrawColor = #0x091E31FF;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    if (bSelected || bPending) {
        borderColor = #0xFFCD32FF;
    } else {
        borderColor = #0x2C8F72FF;
    }

    iconSize = FMin(54, H - 24);
    C.Style = 5;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(12, (H - iconSize) * 0.5);
    C.DrawTileClipped(TrophyIcon, iconSize, iconSize, 0, 0, TrophyIcon.USize, TrophyIcon.VSize);

    contentX = iconSize + 28;
    C.Style = 1;
    C.DrawColor = #0xF2F6FCFF;
    C.SetPos(contentX, 10);
    title = class'BTStaticUtils'.static.FitMessageText(C, CRI.Trophies[Item].Title, W - contentX - 14);
    C.DrawTextClipped(title);

    C.DrawColor = #0x7CE9BCFF;
    C.SetPos(contentX, H - 26);
    C.DrawTextClipped("EARNED");
    C.DrawColor = #0x2C8F72FF;
    C.SetPos(contentX, H - 5);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W - contentX - 14, 1, 0, 0, 1, 1);

    C.DrawColor = borderColor;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, H - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);
    C.SetPos(W - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
}

function bool InternalOnDrawDetails(Canvas C)
{
    local int index;
    local float width, height, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local string title;

    if (CRI == none) {
        return true;
    }

    width = DetailsImage.ActualWidth();
    height = DetailsImage.ActualHeight();
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    oldCenter = C.bCenter;

    C.SetOrigin(DetailsImage.ActualLeft(), DetailsImage.ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;
    C.DrawColor = #0x091E31FF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = #0x24658CFF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 2, 0, 0, 1, 1);

    C.DrawColor = #0xAFC2D4FF;
    C.SetPos(12, 14);
    C.DrawTextClipped("TROPHY COLLECTION");
    C.DrawColor = #0xE6B84CFF;
    C.SetPos(12, 38);
    C.DrawTextClipped(string(CRI.Trophies.Length) @ "TROPHIES EARNED");

    C.DrawColor = #0x35536BFF;
    C.SetPos(12, 66);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width - 24, 1, 0, 0, 1, 1);

    if (CRI.Trophies.Length == 0) {
        C.DrawColor = #0xAFC2D4FF;
        C.SetPos(12, 84);
        C.DrawTextClipped("Earn a trophy by mastering a trial map.");
    } else {
        index = Clamp(SelectedTrophyIndex, 0, CRI.Trophies.Length - 1);
        title = class'BTStaticUtils'.static.FitMessageText(C, CRI.Trophies[index].Title, width - 24);
        C.DrawColor = #0xF2F6FCFF;
        C.SetPos(12, 84);
        C.DrawTextClipped(title);
        C.DrawColor = #0x7CE9BCFF;
        C.SetPos(12, 108);
        C.DrawTextClipped("MASTER TROPHY EARNED");
    }

    C.DrawColor = #0x35536BFF;
    C.SetPos(12, height * 0.55);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width - 24, 1, 0, 0, 1, 1);
    C.DrawColor = #0xAFC2D4FF;
    C.SetPos(12, height * 0.55 + 18);
    C.DrawTextClipped("EXCHANGE RULES");
    C.DrawColor = #0xC5D2DEFF;
    C.SetPos(12, height * 0.55 + 42);
    C.DrawTextClipped("Minimum: 25 trophies");
    C.SetPos(12, height * 0.55 + 62);
    C.DrawTextClipped("Maximum: 45 trophies");
    C.SetPos(12, height * 0.55 + 82);
    C.DrawTextClipped("Exchange for Liandri Credits.");

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
    return true;
}

private function bool ExchangeTrophies()
{
    PlayerOwner().ConsoleCommand( "Mutate ExchangeTrophies" @ eb_Amount.GetText() );
    LoadData();
    return true;
}

function bool InternalOnClick( GUIComponent Sender )
{
    if( Sender == b_Exchange )
    {
        return ExchangeTrophies();
    }

    return false;
}

defaultproperties
{
    TrophyIcon=Texture'CompetitorTrophyIcon'

    Begin Object class=BTGUI_PreviewCanvas name=oTrophiesBackground
        Caption="TROPHIES"
        WinWidth=0.70
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    TrophiesBackground=oTrophiesBackground

    Begin Object class=GUIVertImageListBox name=oTrophiesListBox
        WinWidth=0.670000
        WinHeight=0.750000
        WinLeft=0.015000
        WinTop=0.070000
        bBoundToParent=true
        bScaleToParent=true
        bVisibleWhenEmpty=true
        CellStyle=Cell_FixedCount
        NoVisibleCols=2
        NoVisibleRows=4
        TabOrder=0
        VertBorder=8
        HorzBorder=8
    End Object
    TrophiesListBox=oTrophiesListBox

    Begin Object class=BTGUI_PreviewCanvas name=oDetailsBackground
        Caption="TROPHY DETAILS"
        WinHeight=0.94
        WinLeft=0.71
        WinTop=0.01
        WinWidth=0.29
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    DetailsBackground=oDetailsBackground

    Begin Object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinHeight=0.34
        WinLeft=0.72
        WinTop=0.04
        WinWidth=0.27
        bBoundToParent=true
        bScaleToParent=true
    End Object
    PawnPreview=oPawnPreview

    Begin Object Class=GUIImage Name=oDetailsImage
        WinHeight=0.53
        WinLeft=0.72
        WinTop=0.39
        WinWidth=0.27
        bBoundToParent=true
        bScaleToParent=true
        Image=none
        OnDraw=InternalOnDrawDetails
        RenderWeight=0.10
    End Object
    DetailsImage=oDetailsImage

    Begin Object Class=GUILabel Name=oTrophyCountLabel
        Caption="0 TROPHIES EARNED"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinWidth=0.190000
        WinHeight=0.050000
        WinLeft=0.500000
        WinTop=0.865000
        bBoundToParent=true
        bScaleToParent=true
    End Object
    TrophyCountLabel=oTrophyCountLabel

    begin object class=GUIButton Name=oExchange
        Caption="Exchange Trophies"
        StyleName="BTButton"
        WinLeft=0.170000
        WinTop=0.860000
        WinWidth=0.310000
        WinHeight=0.060000
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
        Hint="Exchange your trophies for Liandri Credits."
    end object
    b_Exchange=oExchange

    Begin Object class=GUIEditBox name=oAmount
        StyleName="BTEditBox"
        bScaleToParent=true
        bBoundToParent=true
        TextStr="All"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        WinLeft=0.015000
        WinTop=0.860000
        WinWidth=0.140000
        WinHeight=0.060000
        Hint="Amount of trophies to exchange"
    End Object
    eb_Amount=oAmount
}
