class BTPlayerRenderTypes extends Object;

enum EPlayerRenderLayer
{
    PRL_Background,
    PRL_Foreground,
    PRL_Overlay
};

enum EPlayerRenderLayoutMode
{
    PRLM_Absolute,
    PRLM_Horizontal
};

enum EPlayerRenderStyle
{
    PRS_Default,
    PRS_Compact,
    PRS_Inline,
    PRS_Expanded
};

const PRC_CountryFlags = 1;
const PRC_NameColors = 2;
const PRC_Decorations = 4;
const PRC_Animations = 8;
const PRC_Interactive = 16;

struct sPlayerRenderContext
{
    var PlayerReplicationInfo PRI;
    var string PlayerName, PlayerId, CountryCode;
    var Font PlayerFont;
    var Color TextColor;
    var float TextScale;
    var name ContextId, CustomContext;
    var EPlayerRenderStyle Style;
    var byte Capabilities;
    var bool bHovered, bSelected, bFocused;
};

struct sRenderSize
{
    var float Width, Height;
    var float MinimumWidth, MinimumHeight;
    var float PaddingLeft, PaddingTop, PaddingRight, PaddingBottom;
};

struct sRenderBounds
{
    var float X, Y, Width, Height;
};

struct sRenderLayout
{
    var sRenderBounds OuterBounds;
    var sRenderBounds ContentBounds;
    var sRenderBounds ElementBounds;
};

struct sPlayerRenderElementLayout
{
    var name Identifier;
    var int ContributorIndex;
    var EPlayerRenderLayer Layer;
    var EPlayerRenderLayoutMode LayoutMode;
    var sRenderBounds Bounds;
    var bool bVisible;
};

struct sPlayerRenderLayout
{
    var int RegistryRevision;
    var sRenderBounds OuterBounds;
    var sRenderBounds ContentBounds;
    var int ElementCount;
    var sPlayerRenderElementLayout Elements[32];
};

defaultproperties
{
}
