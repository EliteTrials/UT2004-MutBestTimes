class BTPlayerRepresentationExampleExtension extends Object
    dependson(BTPlayerRenderTypes);

var private BTPlayerRepresentationProvider Provider;
var private bool bReplacedPlayerName;

function bool Install(BTPlayerRepresentationProvider InProvider, optional bool bReplacePlayerName)
{
    local BTRenderDelegate nameplate, developerBadge, overlay, replacement;

    if (InProvider == none || Provider != none) {
        return false;
    }
    Provider = InProvider;

    nameplate = NewDelegate('ExampleNameplate', PRL_Background, PRLM_Absolute, 0, 0, false, true);
    nameplate.bHasMeasureCallback = true;
    nameplate.bHasRenderCallback = true;
    nameplate.OnMeasure = MeasureNameplate;
    nameplate.OnRender = RenderNameplate;

    developerBadge = NewDelegate('ExampleDeveloperBadge', PRL_Foreground, PRLM_Horizontal, 50, 5, true, true);
    developerBadge.SpacingAfter = 2.0;
    developerBadge.bHasSupportsCallback = true;
    developerBadge.bHasMeasureCallback = true;
    developerBadge.bHasRenderCallback = true;
    developerBadge.OnSupports = SupportsDeveloperBadge;
    developerBadge.OnMeasure = MeasureDeveloperBadge;
    developerBadge.OnRender = RenderDeveloperBadge;

    overlay = NewDelegate('ExampleDecoration', PRL_Overlay, PRLM_Absolute, 50, 0, true, false);
    overlay.bHasSupportsCallback = true;
    overlay.bHasRenderCallback = true;
    overlay.OnSupports = SupportsScoreboardDecoration;
    overlay.OnRender = RenderDecoration;

    if (!Provider.Register(nameplate) || !Provider.Register(developerBadge)
        || !Provider.Register(overlay)) {
        Provider.UnregisterOwner(self);
        Provider = none;
        return false;
    }

    if (bReplacePlayerName) {
        replacement = NewDelegate('PlayerName', PRL_Foreground, PRLM_Horizontal, 0, 100, false, true);
        replacement.bHasSupportsCallback = true;
        replacement.bHasMeasureCallback = true;
        replacement.bHasRenderCallback = true;
        replacement.OnSupports = SupportsPlayerName;
        replacement.OnMeasure = MeasurePlayerName;
        replacement.OnRender = RenderCustomPlayerName;
        if (!Provider.Replace('PlayerName', replacement)) {
            Provider.UnregisterOwner(self);
            Provider = none;
            return false;
        }
        bReplacedPlayerName = true;
    }
    return true;
}

function Cleanup()
{
    if (Provider != none) {
        if (bReplacedPlayerName) {
            Provider.RestoreDefaultPlayerName();
        }
        Provider.UnregisterOwner(self);
        Provider = none;
    }
    bReplacedPlayerName = false;
}

private function BTRenderDelegate NewDelegate(
    name Identifier,
    BTPlayerRenderTypes.EPlayerRenderLayer Layer,
    BTPlayerRenderTypes.EPlayerRenderLayoutMode LayoutMode,
    int Priority,
    int LayoutPriority,
    bool bOptional,
    bool bAffectsDesiredSize)
{
    local BTRenderDelegate D;

    D = new(self) class'BTRenderDelegate';
    D.Identifier = Identifier;
    D.Owner = self;
    D.Layer = Layer;
    D.LayoutMode = LayoutMode;
    D.Priority = Priority;
    D.LayoutPriority = LayoutPriority;
    D.bOptional = bOptional;
    D.bAffectsDesiredSize = bAffectsDesiredSize;
    return D;
}

function bool SupportsDeveloperBadge(BTPlayerRenderTypes.sPlayerRenderContext Context)
{
    return Context.PlayerName != "" && Context.ContextId == 'Scoreboard';
}

function bool MeasureDeveloperBadge(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sRenderSize DesiredSize)
{
    C.StrLen("DEV", DesiredSize.Width, DesiredSize.Height);
    return true;
}

function RenderDeveloperBadge(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sRenderLayout Layout)
{
    local Color badgeColor;

    badgeColor.R = 104;
    badgeColor.G = 216;
    badgeColor.B = 255;
    badgeColor.A = 255;
    C.Style = 1;
    C.DrawColor = badgeColor;
    C.SetOrigin(Layout.ElementBounds.X, Layout.ElementBounds.Y);
    C.SetClip(Layout.ElementBounds.Width, Layout.ElementBounds.Height);
    C.SetPos(0.0, 0.0);
    C.DrawTextClipped("DEV", false);
}

function bool SupportsScoreboardDecoration(BTPlayerRenderTypes.sPlayerRenderContext Context)
{
    return Context.ContextId == 'Scoreboard';
}

function RenderDecoration(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sRenderLayout Layout)
{
    local Color lineColor;

    lineColor.R = 87;
    lineColor.G = 199;
    lineColor.B = 217;
    lineColor.A = 85;
    C.Style = 5;
    C.DrawColor = lineColor;
    C.SetPos(Layout.OuterBounds.X, Layout.OuterBounds.Y + Layout.OuterBounds.Height - 1.0);
    C.DrawTile(Texture'Engine.WhiteTexture', Layout.OuterBounds.Width, 1.0, 0.0, 0.0, 1.0, 1.0);
}

function bool MeasureNameplate(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sRenderSize DesiredSize)
{
    DesiredSize.PaddingLeft = 4.0;
    DesiredSize.PaddingRight = 4.0;
    DesiredSize.PaddingTop = 2.0;
    DesiredSize.PaddingBottom = 2.0;
    return true;
}

function RenderNameplate(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sRenderLayout Layout)
{
    local Color plateColor;

    plateColor.R = 7;
    plateColor.G = 18;
    plateColor.B = 28;
    plateColor.A = 200;
    C.Style = 5;
    C.DrawColor = plateColor;
    C.SetPos(Layout.OuterBounds.X, Layout.OuterBounds.Y);
    C.DrawTile(Texture'Engine.WhiteTexture', Layout.OuterBounds.Width, Layout.OuterBounds.Height,
        0.0, 0.0, 1.0, 1.0);
}

function bool SupportsPlayerName(BTPlayerRenderTypes.sPlayerRenderContext Context)
{
    return Context.PlayerName != "";
}

function bool MeasurePlayerName(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sRenderSize DesiredSize)
{
    C.StrLen(Context.PlayerName, DesiredSize.Width, DesiredSize.Height);
    DesiredSize.MinimumWidth = FMin(8.0, DesiredSize.Width);
    DesiredSize.MinimumHeight = DesiredSize.Height;
    return true;
}

function RenderCustomPlayerName(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sRenderLayout Layout)
{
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
