class BTRenderDelegate extends Object
    dependson(BTPlayerRenderTypes);

var name Identifier;
var Object Owner;
var BTPlayerRenderTypes.EPlayerRenderLayer Layer;
var BTPlayerRenderTypes.EPlayerRenderLayoutMode LayoutMode;
var int Priority, LayoutPriority;
var float SpacingAfter;
var bool bOptional, bAffectsDesiredSize;
var bool bHasSupportsCallback, bHasMeasureCallback, bHasRenderCallback;

delegate bool OnSupports(BTPlayerRenderTypes.sPlayerRenderContext Context);
delegate bool OnMeasure(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out BTPlayerRenderTypes.sRenderSize DesiredSize);
delegate OnRender(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sRenderLayout Layout);

defaultproperties
{
    Layer=PRL_Foreground
    LayoutMode=PRLM_Absolute
    Priority=0
    LayoutPriority=0
    SpacingAfter=0.0
    bOptional=false
    bAffectsDesiredSize=true
    bHasSupportsCallback=false
    bHasMeasureCallback=false
    bHasRenderCallback=false
}
