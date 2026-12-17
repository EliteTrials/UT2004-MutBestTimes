class BTGUI_BriefingItemsListBox extends BTGUI_LevelItemsListBox;

function InitComponent(GUIController controller, GUIComponent owner)
{
    DefaultListClass = string(class'BTGUI_BriefingItemsList');
    super.InitComponent(controller, owner);
}
