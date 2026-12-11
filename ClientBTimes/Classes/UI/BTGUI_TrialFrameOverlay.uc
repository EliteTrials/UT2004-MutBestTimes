class BTGUI_TrialFrameOverlay extends GUIImage;

var() Color AccentTint;

function bool InternalOnDraw(Canvas C)
{
    local float width, height, cornerSize, cornerThickness, outset;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor;

    if (!bVisible) {
        return true;
    }

    width = ActualWidth();
    height = ActualHeight();
    cornerSize = FClamp(width*0.02, 18.0, 30.0);
    cornerThickness = 2.0;
    outset = cornerThickness;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;

    C.SetOrigin(ActualLeft() - outset, ActualTop() - outset);
    C.SetClip(width + 2.0*outset, height + 2.0*outset);
    C.Style = 5;
    C.DrawColor = AccentTint;
    DrawBlock(C, 0.0, 0.0, cornerSize, cornerThickness);
    DrawBlock(C, 0.0, 0.0, cornerThickness, cornerSize);
    DrawBlock(C, width + 2.0*outset - cornerSize, 0.0, cornerSize, cornerThickness);
    DrawBlock(C, width + 2.0*outset - cornerThickness, 0.0, cornerThickness, cornerSize);
    DrawBlock(C, 0.0, height + 2.0*outset - cornerThickness, cornerSize, cornerThickness);
    DrawBlock(C, 0.0, height + 2.0*outset - cornerSize, cornerThickness, cornerSize);
    DrawBlock(C, width + 2.0*outset - cornerSize, height + 2.0*outset - cornerThickness, cornerSize, cornerThickness);
    DrawBlock(C, width + 2.0*outset - cornerThickness, height + 2.0*outset - cornerSize, cornerThickness, cornerSize);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

private function DrawBlock(Canvas C, float X, float Y, float W, float H)
{
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
}

defaultproperties
{
    bAcceptsInput=false
    Image=none
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    OnDraw=InternalOnDraw
}
