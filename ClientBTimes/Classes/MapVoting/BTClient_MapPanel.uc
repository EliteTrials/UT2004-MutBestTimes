class BTClient_MapPanel extends GUIPanel;

var automated GUIImage MapScreenshot;
var automated GUILabel MapLabel;
var automated GUIMultiColumnListBox MapData;
var private automated GUILabel PreviewStatus;
var private automated GUIScrollTextBox MapDescription;
var private automated GUIImage DescriptionBackground;
var transient string SelectedMapName, SelectedSublevelName;
var private bool bDetailsLayout;
var private int HoveredItemIndex;
var private float HoverStartedAt;

var private array<struct sMapKey
{
	var string Key;
	var string Value;
}> MapKeys;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
	super.Initcomponent(MyController, MyOwner);
	MapData.List.Style = Controller.GetStyle( "BTHUD", MapData.List.FontScale );
	MapData.List.GetItemHeight = InternalGetItemHeight;
    MapData.List.OnPreDraw = UpdateMapValueHover;
	MapData.List.OnDrawItem = InternalOnDrawMapValue;
	MapData.List.OnDblClick = InternalOnViewMapValue;
    HoveredItemIndex = -1;
}

private function bool UpdateMapValueHover(Canvas C)
{
    local int hoveredIndex;

    hoveredIndex = -1;
    if (MapData.List.IsInClientBounds() && MapData.List.ItemsPerPage > 0) {
        hoveredIndex = MapData.List.CalculateIndex(true);
    }
    if (hoveredIndex != HoveredItemIndex) {
        HoveredItemIndex = hoveredIndex;
        HoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

function float InternalGetItemHeight( Canvas C )
{
    local float xl, yl;

    MapData.List.Style.TextSize( C, MapData.List.MenuState, "T", xl, yl, MapData.List.FontScale );
    return yl + 8;
}

final function ConfigureDetailsLayout()
{
    bDetailsLayout = true;
    MapLabel.SetPosition(0.0, 0.0, 1.0, 0.075);
    MapLabel.TextAlign = TXTA_Left;
    MapScreenshot.SetPosition(0.0, 0.088, 1.0, 0.37);
    PreviewStatus.SetPosition(MapScreenshot.WinLeft, MapScreenshot.WinTop, MapScreenshot.WinWidth, MapScreenshot.WinHeight);
    MapScreenshot.OnDraw = DrawPreview;
    DescriptionBackground.SetPosition(0.0, 0.48, 1.0, 0.27);
    MapDescription.SetPosition(0.025, 0.50, 0.95, 0.23);
    MapData.SetPosition(0.0, 0.77, 1.0, 0.23);
    MapData.bDisplayHeader = false;
    MapData.Header.OnDraw = SuppressMapDataHeader;
    MapData.Header.SetVisibility(false);
    MapData.Style = Controller.GetStyle("NoBackground", MapData.FontScale);
}

private function bool SuppressMapDataHeader(Canvas C)
{
    return true;
}

private function bool DrawPreview(Canvas C)
{
    local Material preview;
    local float width, height, imageWidth, imageHeight, uSize, vSize, scale;
    local byte oldStyle;
    local Color oldColor;

    if (!MapScreenshot.bVisible) {
        return true;
    }

    width = MapScreenshot.ActualWidth();
    height = MapScreenshot.ActualHeight();
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 1;
    C.DrawColor = #0x0C2438FF;
    C.SetPos(MapScreenshot.ActualLeft(), MapScreenshot.ActualTop());
    C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);

    preview = MapScreenshot.Image;
    if (preview != none) {
        uSize = FMax(1, preview.MaterialUSize());
        vSize = FMax(1, preview.MaterialVSize());
        scale = FMin(width/uSize, height/vSize);
        imageWidth = uSize*scale;
        imageHeight = vSize*scale;
        C.DrawColor = #0xFFFFFFFF;
        C.SetPos(MapScreenshot.ActualLeft() + (width-imageWidth)*0.5, MapScreenshot.ActualTop() + (height-imageHeight)*0.5);
        C.DrawTile(preview, imageWidth, imageHeight, 0, 0, uSize, vSize);
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

delegate OnMapSelected( GUIComponent sender, string mapName );

function InternalOnMapSelected( GUIComponent sender, string mapName )
{
    ShowMapDetails(mapName);
}

final function ShowMapDetails(string mapName, optional string sublevelName, optional string sublevelTitle)
{
	local LevelInfo mapInfo;
	local CacheManager.MapRecord mapRecord;
	local string mapTitle;
    local string description;

    if (bDetailsLayout && mapName != "" && mapName ~= SelectedMapName && sublevelName ~= SelectedSublevelName) {
        return;
    }

    SelectedMapName = mapName;
    SelectedSublevelName = sublevelName;
    Clear();
    if (mapName == "") {
        MapLabel.Caption = "";
        MapScreenshot.Image = none;
        if (bDetailsLayout) {
            MapScreenshot.SetVisibility(false);
            MapDescription.SetVisibility(false);
            DescriptionBackground.SetVisibility(false);
            MapData.SetVisibility(false);
            PreviewStatus.SetVisibility(false);
        }
        return;
    }

    if (Left(mapName, 1) == "*") {
        MapScreenshot.Image = none;
        SetMapDetailsCaption(mapName);
        return;
    }

    if (sublevelName != "") {
        AddValue("Hub", mapName);
        if (sublevelTitle == "") {
            sublevelTitle = sublevelName;
        }
    }

	mapRecord = class'CacheManager'.static.GetMapRecord( mapName );
	if( mapRecord.MapName == "" )
	{
		mapInfo = LevelInfo(DynamicLoadObject(mapName$".LevelInfo0", class'LevelInfo', true));
		if( mapInfo == none )
		{
            MapScreenshot.Image = none;
            SetMapDetailsCaption(Eval(sublevelTitle != "", sublevelTitle, mapName));
            return;
		}

		mapTitle = mapInfo.Title;
		MapScreenshot.Image = mapInfo.Screenshot;
		AddValue( "Author", mapInfo.Author );
        description = mapInfo.Description;
        if (!bDetailsLayout) {
            AddValue("Desc", description);
        }
	}
	else
	{
		mapTitle = mapRecord.FriendlyName;
        MapScreenshot.Image = none;
        if (mapRecord.ScreenshotRef != "") {
            MapScreenshot.Image = Material(DynamicLoadObject(mapRecord.ScreenshotRef, class'Material', true));
        }
		AddValue( "Author", mapRecord.Author );
        if (!bDetailsLayout || mapRecord.PlayerCountMax > 0) {
            if (bDetailsLayout && mapRecord.PlayerCountMin == mapRecord.PlayerCountMax) {
                AddValue("Players", mapRecord.PlayerCountMax);
            } else {
                AddValue(Eval(bDetailsLayout, "Players", "Scale"), mapRecord.PlayerCountMin @ "-" @ mapRecord.PlayerCountMax);
            }
        }
        description = mapRecord.Description;
        if (!bDetailsLayout) {
            AddValue("Desc", description);
        }
		AddValue( "Extra", mapRecord.ExtraInfo );
	}
    if (mapTitle == "") {
        mapTitle = mapName;
    }
    SetMapDetailsCaption(Eval(sublevelTitle != "", sublevelTitle, mapTitle), description);
}

private function SetMapDetailsCaption(string caption, optional string description)
{
    MapLabel.Caption = caption;
    if (bDetailsLayout) {
        MapScreenshot.SetVisibility(true);
        MapDescription.SetVisibility(true);
        DescriptionBackground.SetVisibility(true);
        MapDescription.MyScrollText.bNoTeletype = description == "";
        if (description == "") {
            description = "No description available";
        }
        MapDescription.SetContent(description);
        MapData.SetVisibility(MapKeys.Length > 0);
        MapData.Header.SetVisibility(false);
        PreviewStatus.SetVisibility(MapScreenshot.Image == none);
    }
}

function InternalOnDrawMapValue( Canvas C, int i, float X, float Y, float W, float H, bool bSelected, bool bPending )
{
    local GUIStyles drawStyle;
    local float CellLeft, CellWidth, hoverAge, bracketStretch;
    local bool bHovered;

    bHovered = i == HoveredItemIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - HoverStartedAt;

    Y += 2;
    H -= 2;

    C.Style = 1;
    if (bDetailsLayout) {
        class'BTStaticUtils'.static.DrawDetailsRow(C, i, X, Y, W, H, bSelected, true, true);
        if (bHovered) {
            class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(
                C, X, Y, W, H, byte(100.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge)));
        }
        CellWidth = W*0.32;
        MapData.List.Style.DrawText(C, MSAT_Blurry, X + 10, Y, FMax(0.0, CellWidth - 20), H,
            TXTA_Left, MapKeys[i].Key, MapData.List.FontScale);
        CellLeft = X + CellWidth;
        C.SetDrawColor(27, 62, 84, 255);
        C.SetPos(CellLeft, Y + 4);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H - 8, 0, 0, 1, 1);
        MapData.List.Style.DrawText(C, MSAT_Blurry, CellLeft + 8, Y, FMax(0.0, W - CellWidth - 18), H,
            TXTA_Left, MapKeys[i].Value, MapData.List.FontScale);
        if (bSelected || bHovered) {
            bracketStretch = 0.0;
            if (bHovered) {
                bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
            }
            class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, X, Y, W, H, bracketStretch);
        }
        return;
    }

    C.SetPos(X, Y);
    if (bSelected) {
        C.DrawColor = MapData.List.SelectedStyle.ImgColors[1];
    } else {
        C.DrawColor = MapData.List.SelectedStyle.ImgColors[0];
    }

    C.Style = 5;
    C.DrawTile(Texture'BTScoreBoardBG', W, H, 0, 0, 256, 256);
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

    drawStyle = MapData.List.Style;
    MenuState = MSAT_Blurry;
    if (bSelected || bHovered) {
        MenuState = MSAT_Focused;
    }

    MapData.List.GetCellLeftWidth( 0, CellLeft, CellWidth );
    drawStyle.DrawText( C, MenuState, CellLeft + 6, Y, CellWidth - 12, H, TXTA_Left,
        MapKeys[i].Key, MapData.List.FontScale );

    MapData.List.GetCellLeftWidth( 1, CellLeft, CellWidth );
    drawStyle.DrawText( C, MenuState, CellLeft + 6, Y, CellWidth - 12, H, TXTA_Left,
        MapKeys[i].Value, MapData.List.FontScale );
}

function bool InternalOnViewMapValue( GUIComponent sender )
{
	local string value;

	if( MapData.List.Index == -1 )
		return false;

	value = MapKeys[MapData.List.Index].Value;
	if( value == "" )
		return false;

    Controller.OpenMenu("GUI2K4.GUI2K4QuestionPage");
 	GUIQuestionPage(Controller.TopPage()).SetPosition( 0.05, 0.1, 0.9, 0.8, true );
    GUIQuestionPage(Controller.TopPage()).SetupQuestion(value, QBTN_Ok, QBTN_Ok);
    return true;
}

final function Clear()
{
	MapData.List.Clear();
	MapKeys.Length = 0;
}

final function AddValue( coerce string key, coerce string value )
{
	local int i;

    if (bDetailsLayout && value == "") {
        return;
    }

	i = MapKeys.Length;
	MapKeys.Length = i + 1;
	MapKeys[i].Key = key;
	MapKeys[i].Value = value;
	MapData.List.AddedItem();
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
	StyleName="BTHUD"
	OnMapSelected=InternalOnMapSelected

	begin object class=GUIImage name=oMapScreenshot
		WinWidth=0.5
		WinHeight=1.0
		WinLeft=0.0
		WinTop=0.0
        ImageColor=(R=255,G=255,B=255,A=255)
        ImageStyle=ISTY_Scaled
        ImageRenderStyle=MSTY_Normal
        RenderWeight=0.2
		bScaleToParent=true
		bBoundToParent=true
	end object
	MapScreenshot=oMapScreenshot

	begin object class=GUILabel name=oMapLabel
		Caption="N/A"
		TextAlign=TXTA_Center
		TextColor=(R=255,G=255,B=255,A=255)
		WinWidth=0.5
		WinHeight=0.2
		WinLeft=0.0
		WinTop=0.01
		bScaleToParent=true
		bBoundToParent=true
	end object
	MapLabel=oMapLabel

    begin object class=BTClient_MultiColumnListHeader name=oHeader
        BarStyleName=""
    end object
    begin object class=GUIMultiColumnListBox Name=oGUIMultiColumnListBox
    	StyleName="BTMultiColumnList"
        SelectedStyleName="BTListSelection"

        WinWidth=0.48
        WinHeight=0.993
        WinLeft=0.52
        WinTop=0.0
        bVisibleWhenEmpty=true
        bScaleToParent=true
        bBoundToParent=true
        FontScale=FNS_Small
        HeaderColumnPerc(0)=0.28
        HeaderColumnPerc(1)=0.72
        ColumnHeadings(0)="Key"
        ColumnHeadings(1)="Value"
        Header=oHeader
    end object
    MapData=oGUIMultiColumnListBox

    Begin Object Class=GUILabel Name=oPreviewStatus
        Caption="No screenshot available"
        TextColor=(R=181,G=204,B=221,A=255)
        TextAlign=TXTA_Center
        TextFont="UT2SmallFont"
        bVisible=false
        bScaleToParent=true
        bBoundToParent=true
        RenderWeight=0.4
    End Object
    PreviewStatus=oPreviewStatus

    Begin Object Class=GUIImage Name=oDescriptionBackground
        Image=Texture'Engine.WhiteTexture'
        ImageColor=(R=12,G=36,B=56,A=128)
        ImageStyle=ISTY_Stretched
        ImageRenderStyle=MSTY_Alpha
        RenderWeight=0.2
        bVisible=false
        bScaleToParent=true
        bBoundToParent=true
    End Object
    DescriptionBackground=oDescriptionBackground

    Begin Object Class=GUIScrollTextBox Name=oMapDescription
        StyleName="NoBackground"
        FontScale=FNS_Small
        CharDelay=0.02
        EOLDelay=0.08
        bRepeat=false
        bVisible=false
        bScaleToParent=true
        bBoundToParent=true
    End Object
    MapDescription=oMapDescription
}
