class BTGUI_StatCard extends GUIButton;

var string StatLabel, StatValue, StatPingText;
var bool bSelectedCard;

delegate OnSelectCard(BTGUI_StatCard card);

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    super.InitComponent(inController, inOwner);
    OnDraw = DrawSelection;
    OnClick = SelectStat;
    ContextMenu.OnOpen = OpenStatMenu;
    ContextMenu.OnSelect = SelectStatAction;
}

private function Ping()
{
    local string message;

    message = StatPingText;
    if (message == "") {
        message = "[BestTimes]" @ StatLabel $ ": " $ StatValue;
    }
    class'BTGUI_ChatPing'.static.Send(self, message);
}

private function bool SelectStat(GUIComponent sender)
{
    OnSelectCard(self);
    if (Controller.ShiftPressed) {
        Ping();
    }
    return true;
}

private function bool OpenStatMenu(GUIContextMenu sender)
{
    OnSelectCard(self);
    return true;
}

private function SelectStatAction(GUIContextMenu sender, int index)
{
    if (index == 0) {
        Ping();
    }
}

private function bool DrawSelection(Canvas C)
{
    local float W, H, oldClipX, oldClipY, oldOrgX, oldOrgY, oldX, oldY, thickness;
    local byte oldStyle;
    local Color oldColor;

    if (!bSelectedCard && !IsInBounds()) {
        return true;
    }
    W = ActualWidth();
    H = ActualHeight();
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldX = C.CurX;
    oldY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(W, H);
    C.Style = 1;
    C.DrawColor = #0x34434EFF;
    thickness = 1;
    if (bSelectedCard) {
        C.DrawColor = #0x71C9E8FF;
        thickness = 2;
    }
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, thickness, 0, 0, 1, 1);
    C.SetPos(0, H - thickness);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, thickness, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, H, 0, 0, 1, 1);
    C.SetPos(W - thickness, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, H, 0, 0, 1, 1);
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldX;
    C.CurY = oldY;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    StyleName="NoBackground"
    bVisible=false
    bScaleToParent=true
    bBoundToParent=true
    RenderWeight=0.85
    Hint="Shift+click to ping in chat"
    Begin Object Class=BTGUI_ContextMenu Name=oStatMenu
        ContextItems(0)="Ping in Chat"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oStatMenu
}
