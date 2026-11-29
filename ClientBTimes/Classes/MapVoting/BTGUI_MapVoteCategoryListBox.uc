class BTGUI_MapVoteCategoryListBox extends GUIListBox;

function InitComponent(GUIController controller, GUIComponent menuOwner)
{
    DefaultListClass = string(class'BTGUI_MapVoteCategoryList');
    super.InitComponent(controller, menuOwner);
}
