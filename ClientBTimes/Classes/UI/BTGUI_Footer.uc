class BTGUI_Footer extends GUIMultiComponent;

var automated GUILabel FooterLabel;

function SetText( coerce string newText )
{
	FooterLabel.Caption = newText;
}

defaultproperties
{
	begin object class=GUILabel name=oFooterLabel
		WinLeft=0.00
		WinWidth=1.0
		WinTop=0.0
		WinHeight=1.0
        bScaleToParent=true
        bBoundToParent=true
        FontScale=FNS_Small
        TextColor=(R=181,G=204,B=221,A=255)
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        bTransparent=true
	end object
	FooterLabel=oFooterLabel
}
