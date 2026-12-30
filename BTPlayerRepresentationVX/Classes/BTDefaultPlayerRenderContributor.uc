class BTDefaultPlayerRenderContributor extends Object
    dependson(BTPlayerRenderTypes);

function bool Supports(BTPlayerRenderTypes.sPlayerRenderContext Context)
{
    return Context.PlayerName != "";
}

function bool Measure(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sRenderSize DesiredSize)
{
    if (Context.PlayerName == "") {
        return false;
    }
    C.StrLen(Context.PlayerName, DesiredSize.Width, DesiredSize.Height);
    DesiredSize.MinimumWidth = FMin(DesiredSize.Width, 8.0);
    DesiredSize.MinimumHeight = DesiredSize.Height;
    return true;
}

function Render(Canvas C, BTPlayerRenderTypes.sPlayerRenderContext Context, BTPlayerRenderTypes.sRenderLayout Layout)
{
    if (Layout.ElementBounds.Width <= 0.0 || Layout.ElementBounds.Height <= 0.0) {
        return;
    }
    C.Style = 1;
    C.DrawColor = Context.TextColor;
    C.SetOrigin(Layout.ElementBounds.X, Layout.ElementBounds.Y);
    C.SetClip(Layout.ElementBounds.Width, Layout.ElementBounds.Height);
    C.SetPos(0.0, 0.0);
    C.DrawTextClipped(Context.PlayerName, false);
}

defaultproperties
{
}
