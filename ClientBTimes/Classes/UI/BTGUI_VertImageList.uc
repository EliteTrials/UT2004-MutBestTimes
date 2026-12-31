class BTGUI_VertImageList extends GUIVertImageList;

function int SetIndex(int newIndex)
{
    // GUIVertImageList reads the locked flag before checking whether the index exists.
    if (newIndex < 0 || newIndex >= Elements.Length) {
        return super(GUIListBase).SetIndex(-1);
    }

    return super.SetIndex(newIndex);
}
