class BTPlayerRepresentation extends Object;

var globalconfig string ProviderClassName;

struct sBTPlayerRepresentationCanvasState
{
    var Font Font;
    var float FontScaleX, FontScaleY;
    var Color DrawColor;
    var byte Style;
    var float CurX, CurY, CurYL, OrgX, OrgY, ClipX, ClipY, SpaceX, SpaceY, Z;
    var bool bCenter, bNoSmooth, bForceAlpha, bRenderLevel;
    var float ForcedAlpha;
    var Plane ColorModulate;
};

static final function BTPlayerRepresentationProviderContract FindProvider(
    Canvas C,
    PlayerReplicationInfo PRI)
{
    local PlayerController localPlayer;
    local class<BTPlayerRepresentationProviderContract> providerClass;
    local BTPlayerRepresentationProviderContract candidate, selected;

    if (C != none && C.Viewport != none) {
        localPlayer = C.Viewport.Actor;
    }
    if (localPlayer == none && PRI != none) {
        localPlayer = PlayerController(PRI.Owner);
    }
    if (localPlayer == none) {
        return none;
    }
    if (localPlayer.Level.NetMode == NM_DedicatedServer) {
        return none;
    }

    foreach localPlayer.DynamicActors(class'BTPlayerRepresentationProviderContract', candidate) {
        if (candidate.bDeleteMe || candidate.Owner != localPlayer) {
            continue;
        }
        if (selected == none || string(candidate.Name) < string(selected.Name)) {
            selected = candidate;
        }
    }

    if (selected == none && default.ProviderClassName != "") {
        providerClass = class<BTPlayerRepresentationProviderContract>(
            DynamicLoadObject(default.ProviderClassName, class'Class'));
        if (providerClass != none) {
            selected = localPlayer.Spawn(providerClass, localPlayer);
        }
    }

    return selected;
}

static final function bool MeasurePlayerPresentation(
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
    out float DesiredHeight,
    optional BTPlayerRepresentationProviderContract Provider,
    optional bool bProviderLookupCompleted)
{
    local string resolvedName;
    local float oldWidth, oldHeight;
    local sBTPlayerRepresentationCanvasState canvasState;
    local bool handled;

    DesiredWidth = 0.0;
    DesiredHeight = 0.0;
    if (C == none) {
        return false;
    }

    resolvedName = ResolvePlayerName(PRI, PlayerName);
    if (resolvedName == "") {
        return false;
    }
    NormalizeConstraints(MaxWidth, MaxHeight);
    if (MaxWidth == 0.0 || MaxHeight == 0.0) {
        return true;
    }
    if (Provider == none && !bProviderLookupCompleted) {
        Provider = FindProvider(C, PRI);
    }
    if (Provider != none && !Provider.bDeleteMe) {
        SaveCanvasState(C, canvasState);
        handled = Provider.MeasurePlayerPresentation(C, PRI, resolvedName, PlayerFont, TextColor,
            TextScale, MaxWidth, MaxHeight, ContextId, DesiredWidth, DesiredHeight);
        RestoreCanvasState(C, canvasState);
        if (handled) {
            ClampSize(DesiredWidth, DesiredHeight, MaxWidth, MaxHeight);
            return true;
        }
    }

    SaveCanvasState(C, canvasState);
    PrepareCanvas(C, PlayerFont, TextScale);
    C.StrLen(resolvedName, oldWidth, oldHeight);
    RestoreCanvasState(C, canvasState);

    DesiredWidth = oldWidth;
    DesiredHeight = oldHeight;
    ClampSize(DesiredWidth, DesiredHeight, MaxWidth, MaxHeight);
    return true;
}

static final function bool RenderPlayerPresentation(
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
    out float RenderedHeight,
    optional BTPlayerRepresentationProviderContract Provider,
    optional bool bProviderLookupCompleted)
{
    local string resolvedName;
    local float oldWidth, oldHeight;
    local float availableClipX, availableClipY;
    local sBTPlayerRepresentationCanvasState canvasState;
    local bool handled;

    RenderedWidth = 0.0;
    RenderedHeight = 0.0;
    if (C == none) {
        return false;
    }

    resolvedName = ResolvePlayerName(PRI, PlayerName);
    if (resolvedName == "") {
        return false;
    }
    NormalizeConstraints(MaxWidth, MaxHeight);
    if (MaxWidth == 0.0 || MaxHeight == 0.0) {
        return true;
    }
    if (Provider == none && !bProviderLookupCompleted) {
        Provider = FindProvider(C, PRI);
    }

    SaveCanvasState(C, canvasState);

    PrepareCanvas(C, PlayerFont, TextScale);
    C.StrLen(resolvedName, oldWidth, oldHeight);
    RenderedWidth = oldWidth;
    RenderedHeight = oldHeight;
    ClampSize(RenderedWidth, RenderedHeight, MaxWidth, MaxHeight);
    RestoreCanvasState(C, canvasState);

    if (Provider != none && !Provider.bDeleteMe) {
        handled = Provider.RenderPlayerPresentation(C, PRI, resolvedName, PlayerFont, TextColor,
            TextScale, X, Y, MaxWidth, MaxHeight, ContextId, RenderedWidth, RenderedHeight);
    }
    if (!handled) {
        RestoreCanvasState(C, canvasState);
        C.Font = PlayerFont;
        if (C.Font == none) {
            C.Font = canvasState.Font;
        }
        if (C.Font == none) {
            C.Font = C.MedFont;
        }
        C.FontScaleX = canvasState.FontScaleX * EffectiveScale(TextScale);
        C.FontScaleY = canvasState.FontScaleY * EffectiveScale(TextScale);
        C.Style = 1;
        C.DrawColor = TextColor;
        C.bCenter = false;
        C.SetOrigin(X, Y);
        availableClipX = canvasState.OrgX + canvasState.ClipX - X;
        availableClipY = canvasState.OrgY + canvasState.ClipY - Y;
        C.SetClip(ResolvedLimit(MaxWidth, availableClipX), ResolvedLimit(MaxHeight, availableClipY));
        C.SetPos(0.0, 0.0);
        C.DrawTextClipped(resolvedName, false);
    }

    RestoreCanvasState(C, canvasState);
    ClampSize(RenderedWidth, RenderedHeight, MaxWidth, MaxHeight);
    return true;
}

static final function string ResolvePlayerName(PlayerReplicationInfo PRI, string PlayerName)
{
    if (PlayerName != "") {
        return PlayerName;
    }
    if (PRI != none) {
        return PRI.PlayerName;
    }
    return "";
}

static final function NormalizeConstraints(out float MaxWidth, out float MaxHeight)
{
    if (MaxWidth < -1.0) {
        MaxWidth = 0.0;
    }
    if (MaxHeight < -1.0) {
        MaxHeight = 0.0;
    }
}

static final function float EffectiveScale(float TextScale)
{
    if (TextScale <= 0.0) {
        return 1.0;
    }
    return TextScale;
}

static final function PrepareCanvas(Canvas C, Font PlayerFont, float TextScale)
{
    if (PlayerFont != none) {
        C.Font = PlayerFont;
    }
    C.FontScaleX *= EffectiveScale(TextScale);
    C.FontScaleY *= EffectiveScale(TextScale);
}

static final function float ResolvedLimit(float Limit, float ExistingLimit)
{
    ExistingLimit = FMax(0.0, ExistingLimit);
    if (Limit < 0.0) {
        return ExistingLimit;
    }
    if (ExistingLimit > 0.0 && ExistingLimit < Limit) {
        return ExistingLimit;
    }
    return Limit;
}

static final function ClampSize(out float Width, out float Height, float MaxWidth, float MaxHeight)
{
    if (MaxWidth >= 0.0 && Width > MaxWidth) {
        Width = MaxWidth;
    }
    if (MaxHeight >= 0.0 && Height > MaxHeight) {
        Height = MaxHeight;
    }
}

static final function SaveCanvasState(Canvas C, out sBTPlayerRepresentationCanvasState SavedState)
{
    SavedState.Font = C.Font;
    SavedState.FontScaleX = C.FontScaleX;
    SavedState.FontScaleY = C.FontScaleY;
    SavedState.DrawColor = C.DrawColor;
    SavedState.Style = C.Style;
    SavedState.CurX = C.CurX;
    SavedState.CurY = C.CurY;
    SavedState.CurYL = C.CurYL;
    SavedState.OrgX = C.OrgX;
    SavedState.OrgY = C.OrgY;
    SavedState.ClipX = C.ClipX;
    SavedState.ClipY = C.ClipY;
    SavedState.SpaceX = C.SpaceX;
    SavedState.SpaceY = C.SpaceY;
    SavedState.bCenter = C.bCenter;
    SavedState.bNoSmooth = C.bNoSmooth;
    SavedState.Z = C.Z;
    SavedState.ColorModulate = C.ColorModulate;
    SavedState.bForceAlpha = C.bForceAlpha;
    SavedState.ForcedAlpha = C.ForcedAlpha;
    SavedState.bRenderLevel = C.bRenderLevel;
}

static final function RestoreCanvasState(Canvas C, sBTPlayerRepresentationCanvasState SavedState)
{
    C.Font = SavedState.Font;
    C.FontScaleX = SavedState.FontScaleX;
    C.FontScaleY = SavedState.FontScaleY;
    C.DrawColor = SavedState.DrawColor;
    C.Style = SavedState.Style;
    C.CurX = SavedState.CurX;
    C.CurY = SavedState.CurY;
    C.CurYL = SavedState.CurYL;
    C.OrgX = SavedState.OrgX;
    C.OrgY = SavedState.OrgY;
    C.ClipX = SavedState.ClipX;
    C.ClipY = SavedState.ClipY;
    C.SpaceX = SavedState.SpaceX;
    C.SpaceY = SavedState.SpaceY;
    C.bCenter = SavedState.bCenter;
    C.bNoSmooth = SavedState.bNoSmooth;
    C.Z = SavedState.Z;
    C.ColorModulate = SavedState.ColorModulate;
    C.bForceAlpha = SavedState.bForceAlpha;
    C.ForcedAlpha = SavedState.ForcedAlpha;
    C.bRenderLevel = SavedState.bRenderLevel;
}

defaultproperties
{
    ProviderClassName=""
}
