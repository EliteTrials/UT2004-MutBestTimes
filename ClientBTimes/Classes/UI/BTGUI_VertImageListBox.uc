class BTGUI_VertImageListBox extends GUIVertImageListBox;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    DefaultListClass = string(class'BTGUI_VertImageList');
    super.InitComponent(MyController, MyOwner);
}
