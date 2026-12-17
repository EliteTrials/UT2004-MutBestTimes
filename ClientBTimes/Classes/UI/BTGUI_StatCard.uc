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
    if (bSelectedCard || IsInBounds()) {
        class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(C,
            ActualLeft(), ActualTop(), ActualWidth(), ActualHeight(), 35 + 30*int(bSelectedCard));
    }
    return true;
}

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
