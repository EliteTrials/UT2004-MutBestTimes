class BTPlayerRepresentationProvider extends BTPlayerRepresentationProviderContract
    dependson(BTPlayerRenderTypes);

var private BTPlayerRenderRegistry Registry;
var private BTDefaultPlayerRenderContributor DefaultContributor;
var private BTRenderDelegate DefaultNameDelegate;

simulated event PostBeginPlay()
{
    super.PostBeginPlay();
    Registry = new(self) class'BTPlayerRenderRegistry';
    DefaultContributor = new(self) class'BTDefaultPlayerRenderContributor';
    DefaultNameDelegate = new(self) class'BTRenderDelegate';
    DefaultNameDelegate.Identifier = 'PlayerName';
    DefaultNameDelegate.Owner = DefaultContributor;
    DefaultNameDelegate.Layer = PRL_Foreground;
    DefaultNameDelegate.LayoutMode = PRLM_Horizontal;
    DefaultNameDelegate.Priority = 0;
    DefaultNameDelegate.LayoutPriority = 100;
    DefaultNameDelegate.bHasSupportsCallback = true;
    DefaultNameDelegate.bHasMeasureCallback = true;
    DefaultNameDelegate.bHasRenderCallback = true;
    DefaultNameDelegate.OnSupports = DefaultContributor.Supports;
    DefaultNameDelegate.OnMeasure = DefaultContributor.Measure;
    DefaultNameDelegate.OnRender = DefaultContributor.Render;
    Registry.Register(DefaultNameDelegate);
}

simulated function bool MeasurePlayerPresentation(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float MaxWidth,
    float MaxHeight,
    name ContextId,
    out float DesiredWidth,
    out float DesiredHeight)
{
    local BTPlayerRenderTypes.sPlayerRenderContext Context;

    BuildContext(Context, PRI, PlayerName, PlayerFont, TextColor, TextScale, ContextId);
    return MeasureContext(C, Context, MaxWidth, MaxHeight, DesiredWidth, DesiredHeight);
}

simulated function bool RenderPlayerPresentation(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float X,
    float Y,
    float MaxWidth,
    float MaxHeight,
    name ContextId,
    out float RenderedWidth,
    out float RenderedHeight)
{
    local BTPlayerRenderTypes.sPlayerRenderContext Context;
    local BTPlayerRenderTypes.sPlayerRenderLayout Layout;

    BuildContext(Context, PRI, PlayerName, PlayerFont, TextColor, TextScale, ContextId);
    if (!Registry.Arrange(C, Context, X, Y, MaxWidth, MaxHeight, Layout)) {
        RenderedWidth = 0.0;
        RenderedHeight = 0.0;
        return false;
    }
    if (!Registry.RenderArranged(C, Context, Layout)) {
        RenderedWidth = 0.0;
        RenderedHeight = 0.0;
        return false;
    }
    RenderedWidth = Layout.OuterBounds.Width;
    RenderedHeight = Layout.OuterBounds.Height;
    return true;
}

function bool Register(BTRenderDelegate D)
{
    return Registry.Register(D);
}

function bool Replace(name Identifier, BTRenderDelegate D)
{
    return Registry.Replace(Identifier, D);
}

function bool RestoreDefaultPlayerName()
{
    return Registry != none && DefaultNameDelegate != none
        && Registry.Replace('PlayerName', DefaultNameDelegate);
}

function bool Unregister(name Identifier)
{
    return Registry.Unregister(Identifier);
}

function int UnregisterOwner(Object Owner)
{
    return Registry.UnregisterOwner(Owner);
}

function int GetContributorCount()
{
    return Registry.GetContributorCount();
}

function bool SetElementSpacing(float Spacing)
{
    return Registry != none && Registry.SetElementSpacing(Spacing);
}

function bool MeasureContext(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out float DesiredWidth,
    out float DesiredHeight)
{
    local BTPlayerRepresentation.sBTPlayerRepresentationCanvasState canvasState;
    local bool result;

    DesiredWidth = 0.0;
    DesiredHeight = 0.0;
    if (C == none || Registry == none) {
        return false;
    }
    class'BTPlayerRepresentation'.static.SaveCanvasState(C, canvasState);
    if (Context.PlayerFont == none) {
        Context.PlayerFont = C.Font;
    }
    Context.TextScale = class'BTPlayerRepresentation'.static.EffectiveScale(Context.TextScale);
    class'BTPlayerRepresentation'.static.PrepareCanvas(C, Context.PlayerFont, Context.TextScale);
    Context.PlayerFont = C.Font;
    result = Registry.Measure(C, Context, MaxWidth, MaxHeight, DesiredWidth, DesiredHeight);
    class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
    return result;
}

function bool Arrange(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float X,
    float Y,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sPlayerRenderLayout Layout)
{
    local BTPlayerRepresentation.sBTPlayerRepresentationCanvasState canvasState;
    local bool result;

    Layout.ElementCount = 0;
    if (C == none || Registry == none) {
        return false;
    }
    class'BTPlayerRepresentation'.static.SaveCanvasState(C, canvasState);
    if (Context.PlayerFont == none) {
        Context.PlayerFont = C.Font;
    }
    Context.TextScale = class'BTPlayerRepresentation'.static.EffectiveScale(Context.TextScale);
    class'BTPlayerRepresentation'.static.PrepareCanvas(C, Context.PlayerFont, Context.TextScale);
    Context.PlayerFont = C.Font;
    result = Registry.Arrange(C, Context, X, Y, MaxWidth, MaxHeight, Layout);
    class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
    return result;
}

function bool RenderArranged(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sPlayerRenderLayout Layout)
{
    local BTPlayerRepresentation.sBTPlayerRepresentationCanvasState canvasState;
    local bool result;

    if (C == none || Registry == none) {
        return false;
    }
    class'BTPlayerRepresentation'.static.SaveCanvasState(C, canvasState);
    if (Context.PlayerFont == none) {
        Context.PlayerFont = C.Font;
    }
    Context.TextScale = class'BTPlayerRepresentation'.static.EffectiveScale(Context.TextScale);
    class'BTPlayerRepresentation'.static.PrepareCanvas(C, Context.PlayerFont, Context.TextScale);
    Context.PlayerFont = C.Font;
    result = Registry.RenderArranged(C, Context, Layout);
    class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
    return result;
}

private final function BuildContext(
    out BTPlayerRenderTypes.sPlayerRenderContext Context,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    name ContextId)
{
    Context.PRI = PRI;
    Context.PlayerName = PlayerName;
    Context.PlayerFont = PlayerFont;
    Context.TextColor = TextColor;
    Context.TextScale = TextScale;
    Context.ContextId = ContextId;
    Context.Style = PRS_Default;
    Context.Capabilities = 31;
}

defaultproperties
{
    RemoteRole=ROLE_None
    bHidden=true
    bAlwaysRelevant=false
    bCollideActors=false
    bBlockActors=false
    bBlockPlayers=false
    bCollideWorld=false
}
