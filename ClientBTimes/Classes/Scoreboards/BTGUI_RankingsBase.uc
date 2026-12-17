class BTGUI_RankingsBase extends UT2K4TabPanel
    abstract;

var private automated GUILabel EmptyListLabel;
var private automated GUIButton RankingRulesButton;

static function BTClient_ClientReplication GetCRI(PlayerReplicationInfo PRI)
{
    if (PRI == none) {
        return none;
    }

    return class'BTClient_ClientReplication'.static.GetCRI(PRI);
}

delegate OnQueryPlayer(coerce string playerId);

protected function bool PingRankingClick(GUIComponent sender)
{
    local GUIMultiColumnList list;

    list = GUIMultiColumnList(sender);
    // OnClick replaces GUIVertList.InternalOnClick, which sets the selected row.
    if (list == none || !list.InternalOnClick(sender)) {
        return false;
    }
    if (Controller.ShiftPressed) {
        class'BTGUI_ChatPing'.static.Send(self, class'BTGUI_ChatPing'.static.RankingPing(list, list.Index));
    }
    return true;
}

protected function bool HandleRankingPing(GUIContextMenu menu, int index, GUIMultiColumnList list)
{
    if (index < 0 || index >= menu.ContextItems.Length || menu.ContextItems[index] != "Ping in Chat") {
        return false;
    }
    class'BTGUI_ChatPing'.static.Send(self, class'BTGUI_ChatPing'.static.RankingPing(list, list.Index));
    return true;
}

function InitPanel()
{
    MyButton.Style = Controller.GetStyle("BTTabButton", MyButton.FontScale);
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local GUITabControl tabs;
    local float availableHeight;

    tabs = GUITabControl(MenuOwner);
    if (tabs == none) {
        return false;
    }

    // Native docking can extend panels to the tab control's owner's bottom.
    availableHeight = tabs.ActualTop() + tabs.ActualHeight() - ActualTop();
    if (availableHeight > 0 && availableHeight < ActualHeight()) {
        WinHeight = RelativeHeight(availableHeight);
        return true;
    }

    return false;
}

protected final function LayoutStatusFooter(GUIComponent rows, BTGUI_Footer footer)
{
    local GUITabControl tabs;
    local float bottom, height, top, inset, gap, buttonWidth, rowsHeight;

    bottom = ActualTop() + ActualHeight();
    tabs = GUITabControl(MenuOwner);
    if (tabs != none) {
        bottom = FMin(bottom, tabs.ActualTop() + tabs.ActualHeight());
    }

    height = FClamp((bottom - ActualTop())*0.038, 26.0, 40.0);
    inset = FClamp(ActualWidth()*0.012, 8.0, 16.0);
    gap = inset*0.75;
    top = bottom - height;
    if (top <= rows.ActualTop() + gap) {
        return;
    }

    buttonWidth = FMin(192.0, ActualWidth()*0.42);
    footer.SetPosition(ActualLeft(), top, ActualWidth() - buttonWidth - gap, height, true);
    RankingRulesButton.SetPosition(ActualLeft() + ActualWidth() - buttonWidth, top + 1.0, buttonWidth, height - 2.0, true);
    rowsHeight = top - gap - rows.ActualTop();
    rows.SetPosition(ActualLeft(), rows.ActualTop(), ActualWidth(), rowsHeight, true);
    EmptyListLabel.SetPosition(ActualLeft() + inset*2.0, rows.ActualTop() + rowsHeight*0.40,
        ActualWidth() - inset*4.0, rowsHeight*0.25, true);
}

protected final function SetEmptyListText(string message)
{
    EmptyListLabel.Caption = message;
    EmptyListLabel.SetVisibility(message != "");
}

private function bool OpenRankingRules(GUIComponent sender)
{
    local BTClient_ClientReplication client;
    local GUIQuestionPage rules;
    local string mapRule, playerRule, message;

    client = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (client != none && client.MRI != none) {
        mapRule = "An eligible map becomes ranked after" @ client.MRI.MapRatingMinRecords @ "player records.";
        playerRule = "An all-time player rating requires" @ client.MRI.PlayerRatingMinRecords @ "ranked map records.";
    } else {
        mapRule = "Map ratings and medals unlock when an eligible map has enough player records.";
        playerRule = "An all-time player rating requires records on ranked maps.";
    }
    message = mapRule @ playerRule
        $ "||Medals are awarded to eligible personal bests once a map ranks, including existing records."
        $ "||Gold through Sapphire use the 10th, 20th, 35th, 50th, 65th and 80th percentiles of other players' times. A cap based on the fastest few times keeps targets competitive."
        $ "||Tied times share a rank. Higher medals include the lower tiers, and earned medals carry forward when you improve."
        $ "||The #1 star marks a current best time, including ties.";
    if (Controller.OpenMenu("GUI2K4.GUI2K4QuestionPage")) {
        rules = GUIQuestionPage(Controller.TopPage());
        if (rules != none) {
            rules.SetPosition(0.17, 0.19, 0.66, 0.62);
            rules.SetupQuestion(message, QBTN_Ok, QBTN_Ok);
        }
    }
    return true;
}

defaultproperties
{
    Begin Object Class=GUILabel Name=oEmptyListLabel
        TextAlign=TXTA_Center
        VertAlign=TXTA_Center
        TextColor=(R=187,G=211,B=231,A=255)
        bMultiLine=true
        bAcceptsInput=false
        bVisible=false
        RenderWeight=0.90
    End Object
    EmptyListLabel=oEmptyListLabel

    Begin Object Class=GUIButton Name=oRankingRulesButton
        Caption="Rating & Medals"
        Hint="How maps and players qualify for ratings, and how medals are earned."
        StyleName="BTButton"
        FontScale=FNS_Small
        OnClick=OpenRankingRules
        RenderWeight=0.85
    End Object
    RankingRulesButton=oRankingRulesButton

    OnPreDraw=InternalOnPreDrawLayout
}
