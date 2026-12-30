class BTPlayerRenderRegistry extends Object
    dependson(BTPlayerRenderTypes)
    dependson(BTPlayerRepresentation);

const MaxContributors = 32;
const DefaultElementSpacing = 3.0;

struct sResolvedContributor
{
    var BTRenderDelegate Delegate;
    var BTPlayerRenderTypes.sRenderSize DesiredSize;
    var float ArrangedWidth;
    var bool bVisible;
};

var private array<BTRenderDelegate> Contributors;
var private int Revision;
var private bool bInOperation;
var private float ElementSpacing;

function bool SetElementSpacing(float Spacing)
{
    if (bInOperation) {
        return false;
    }
    ElementSpacing = FMax(0.0, Spacing);
    ++Revision;
    return true;
}

function bool Register(BTRenderDelegate D)
{
    local int i;

    if (bInOperation || D == none || D.Owner == none || D.Identifier == ''
        || Contributors.Length >= MaxContributors) {
        return false;
    }
    for (i = 0; i < Contributors.Length; ++i) {
        if (Contributors[i] != none && Contributors[i].Identifier == D.Identifier) {
            return false;
        }
    }

    Contributors[Contributors.Length] = D;
    SortContributors();
    ++Revision;
    return true;
}

function bool Replace(name Identifier, BTRenderDelegate D)
{
    local int i;

    if (bInOperation || Identifier == '' || D == none || D.Owner == none || D.Identifier != Identifier) {
        return false;
    }
    for (i = 0; i < Contributors.Length; ++i) {
        if (Contributors[i] != none && Contributors[i].Identifier == Identifier) {
            Contributors[i] = D;
            SortContributors();
            ++Revision;
            return true;
        }
    }
    return false;
}

function bool Unregister(name Identifier)
{
    local int i;

    if (bInOperation || Identifier == '') {
        return false;
    }
    for (i = 0; i < Contributors.Length; ++i) {
        if (Contributors[i] != none && Contributors[i].Identifier == Identifier) {
            Contributors.Remove(i, 1);
            ++Revision;
            return true;
        }
    }
    return false;
}

function int UnregisterOwner(Object Owner)
{
    local int i, removed;

    if (bInOperation || Owner == none) {
        return 0;
    }
    for (i = Contributors.Length - 1; i >= 0; --i) {
        if (Contributors[i] == none || Contributors[i].Owner == Owner) {
            Contributors.Remove(i, 1);
            ++removed;
        }
    }
    if (removed > 0) {
        ++Revision;
    }
    return removed;
}

function int GetContributorCount()
{
    return Contributors.Length;
}

function bool Measure(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    float MaxWidth,
    float MaxHeight,
    out float DesiredWidth,
    out float DesiredHeight)
{
    local BTPlayerRenderTypes.sPlayerRenderLayout Layout;

    DesiredWidth = 0.0;
    DesiredHeight = 0.0;
    if (!Arrange(C, Context, 0.0, 0.0, MaxWidth, MaxHeight, Layout)) {
        return false;
    }
    DesiredWidth = Layout.OuterBounds.Width;
    DesiredHeight = Layout.OuterBounds.Height;
    return true;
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
    local sResolvedContributor Resolved[32];
    local BTPlayerRenderTypes.sRenderSize measuredSize;
    local BTPlayerRenderTypes.sPlayerRenderElementLayout elementLayout;
    local BTPlayerRenderTypes.sRenderBounds bounds;
    local BTPlayerRepresentation.sBTPlayerRepresentationCanvasState canvasState;
    local int i, count, dropIndex, iteration;
    local float padLeft, padTop, padRight, padBottom;
    local float backgroundMinWidth, backgroundMinHeight, requiredWidth, requiredHeight;
    local float foregroundWidth, foregroundHeight, absoluteWidth, absoluteHeight;
    local float horizontalCount, widthWithoutName, spacingTotal, availableForName;
    local float outerWidth, outerHeight, cursorX, elementWidth, elementHeight;
    local BTPlayerRenderTypes.EPlayerRenderLayer lastHorizontalLayer, nameLayer;
    local BTRenderDelegate previousHorizontal;
    local bool bHasHorizontalLayer, bHasPlayerName;
    local bool bFits;

    Layout.ElementCount = 0;
    Layout.RegistryRevision = Revision;
    Layout.OuterBounds.X = X;
    Layout.OuterBounds.Y = Y;
    Layout.OuterBounds.Width = 0.0;
    Layout.OuterBounds.Height = 0.0;
    if (bInOperation || C == none) {
        return false;
    }
    if (MaxWidth < -1.0) {
        MaxWidth = 0.0;
    }
    if (MaxHeight < -1.0) {
        MaxHeight = 0.0;
    }

    bInOperation = true;
    count = Min(Contributors.Length, MaxContributors);
    padLeft = 0.0;
    padTop = 0.0;
    padRight = 0.0;
    padBottom = 0.0;

    for (i = 0; i < count; ++i) {
        if (Contributors[i] == none || Contributors[i].Owner == none) {
            continue;
        }
        if (Contributors[i].bHasSupportsCallback && !Contributors[i].OnSupports(Context)) {
            continue;
        }
        measuredSize.Width = 0.0;
        measuredSize.Height = 0.0;
        measuredSize.MinimumWidth = 0.0;
        measuredSize.MinimumHeight = 0.0;
        measuredSize.PaddingLeft = 0.0;
        measuredSize.PaddingTop = 0.0;
        measuredSize.PaddingRight = 0.0;
        measuredSize.PaddingBottom = 0.0;
        if (Contributors[i].bHasMeasureCallback) {
            class'BTPlayerRepresentation'.static.SaveCanvasState(C, canvasState);
            if (!Contributors[i].OnMeasure(C, Context, MaxWidth, MaxHeight, measuredSize)) {
                class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
                continue;
            }
            class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
        }
        measuredSize.Width = FMax(0.0, measuredSize.Width);
        measuredSize.Height = FMax(0.0, measuredSize.Height);
        measuredSize.MinimumWidth = FMax(0.0, measuredSize.MinimumWidth);
        measuredSize.MinimumHeight = FMax(0.0, measuredSize.MinimumHeight);

        Resolved[Layout.ElementCount].Delegate = Contributors[i];
        Resolved[Layout.ElementCount].DesiredSize = measuredSize;
        Resolved[Layout.ElementCount].ArrangedWidth = measuredSize.Width;
        Resolved[Layout.ElementCount].bVisible = true;

        elementLayout.Identifier = Contributors[i].Identifier;
        elementLayout.ContributorIndex = i;
        elementLayout.Layer = Contributors[i].Layer;
        elementLayout.LayoutMode = Contributors[i].LayoutMode;
        elementLayout.Bounds.X = X;
        elementLayout.Bounds.Y = Y;
        elementLayout.Bounds.Width = 0.0;
        elementLayout.Bounds.Height = 0.0;
        elementLayout.bVisible = true;
        Layout.Elements[Layout.ElementCount] = elementLayout;
        ++Layout.ElementCount;

    }

    for (iteration = 0; iteration <= MaxContributors; ++iteration) {
        padLeft = 0.0;
        padTop = 0.0;
        padRight = 0.0;
        padBottom = 0.0;
        backgroundMinWidth = 0.0;
        backgroundMinHeight = 0.0;
        for (i = 0; i < Layout.ElementCount; ++i) {
            if (!Resolved[i].bVisible || Resolved[i].Delegate.Layer != PRL_Background
                || !Resolved[i].Delegate.bAffectsDesiredSize) {
                continue;
            }
            padLeft = FMax(padLeft, FMax(0.0, Resolved[i].DesiredSize.PaddingLeft));
            padTop = FMax(padTop, FMax(0.0, Resolved[i].DesiredSize.PaddingTop));
            padRight = FMax(padRight, FMax(0.0, Resolved[i].DesiredSize.PaddingRight));
            padBottom = FMax(padBottom, FMax(0.0, Resolved[i].DesiredSize.PaddingBottom));
            backgroundMinWidth = FMax(backgroundMinWidth, Resolved[i].DesiredSize.MinimumWidth);
            backgroundMinHeight = FMax(backgroundMinHeight, Resolved[i].DesiredSize.MinimumHeight);
        }
        CalculateRequired(Resolved, Layout, foregroundWidth, foregroundHeight,
            absoluteWidth, absoluteHeight, padLeft, padTop, padRight, padBottom,
            backgroundMinWidth, backgroundMinHeight, spacingTotal, horizontalCount,
            requiredWidth, requiredHeight);
        outerWidth = requiredWidth;
        outerHeight = requiredHeight;
        bFits = (MaxWidth < 0.0 || outerWidth <= MaxWidth)
            && (MaxHeight < 0.0 || outerHeight <= MaxHeight);
        if (bFits) {
            break;
        }

        dropIndex = FindLowestOptional(Resolved, Layout);
        if (dropIndex < 0) {
            break;
        }
        Resolved[dropIndex].bVisible = false;
        Layout.Elements[dropIndex].bVisible = false;
    }

    if (MaxWidth >= 0.0 && requiredWidth > MaxWidth) {
        widthWithoutName = 0.0;
        spacingTotal = 0.0;
        horizontalCount = 0.0;
        previousHorizontal = none;
        bHasPlayerName = false;
        for (i = 0; i < Layout.ElementCount; ++i) {
            if (Resolved[i].bVisible && Resolved[i].Delegate.Identifier == 'PlayerName'
                && Resolved[i].Delegate.LayoutMode == PRLM_Horizontal) {
                nameLayer = Resolved[i].Delegate.Layer;
                bHasPlayerName = true;
                break;
            }
        }
        if (bHasPlayerName) {
            for (i = 0; i < Layout.ElementCount; ++i) {
                if (!Resolved[i].bVisible || Resolved[i].Delegate.Layer != nameLayer
                    || Resolved[i].Delegate.LayoutMode != PRLM_Horizontal
                    || (nameLayer == PRL_Overlay && !Resolved[i].Delegate.bAffectsDesiredSize)) {
                    continue;
                }
                if (horizontalCount > 0.0) {
                    spacingTotal += ElementSpacing
                        + FMax(0.0, previousHorizontal.SpacingAfter);
                }
                if (Resolved[i].Delegate.Identifier != 'PlayerName') {
                    widthWithoutName += Resolved[i].DesiredSize.Width;
                }
                horizontalCount += 1.0;
                previousHorizontal = Resolved[i].Delegate;
            }
        }
        for (i = 0; i < Layout.ElementCount; ++i) {
            if (bHasPlayerName && Resolved[i].bVisible && Resolved[i].Delegate.Identifier == 'PlayerName'
                && Resolved[i].Delegate.LayoutMode == PRLM_Horizontal) {
                availableForName = MaxWidth - padLeft - padRight - widthWithoutName
                    - spacingTotal;
                Resolved[i].ArrangedWidth = FMax(0.0, availableForName);
                break;
            }
        }
        outerWidth = MaxWidth;
    }

    if (MaxHeight >= 0.0 && requiredHeight > MaxHeight) {
        outerHeight = MaxHeight;
    }
    if (MaxWidth >= 0.0 && requiredWidth <= MaxWidth) {
        outerWidth = requiredWidth;
    }
    if (MaxHeight < 0.0) {
        outerHeight = requiredHeight;
    }
    if (MaxWidth < 0.0) {
        outerWidth = requiredWidth;
    }
    outerWidth = FMax(0.0, outerWidth);
    outerHeight = FMax(0.0, outerHeight);

    Layout.OuterBounds.X = X;
    Layout.OuterBounds.Y = Y;
    Layout.OuterBounds.Width = outerWidth;
    Layout.OuterBounds.Height = outerHeight;
    Layout.ContentBounds.X = X + FMin(padLeft, outerWidth);
    Layout.ContentBounds.Y = Y + FMin(padTop, outerHeight);
    Layout.ContentBounds.Width = FMax(0.0, outerWidth - padLeft - padRight);
    Layout.ContentBounds.Height = FMax(0.0, outerHeight - padTop - padBottom);

    cursorX = Layout.ContentBounds.X;
    horizontalCount = 0.0;
    bHasHorizontalLayer = false;
    for (i = 0; i < Layout.ElementCount; ++i) {
        bounds.X = Layout.ContentBounds.X;
        bounds.Y = Layout.ContentBounds.Y;
        bounds.Width = Layout.ContentBounds.Width;
        bounds.Height = Layout.ContentBounds.Height;
        if (!Resolved[i].bVisible) {
            bounds.Width = 0.0;
            bounds.Height = 0.0;
        } else if (Resolved[i].Delegate.Layer == PRL_Background) {
            bounds.X = Layout.OuterBounds.X;
            bounds.Y = Layout.OuterBounds.Y;
            bounds.Width = Layout.OuterBounds.Width;
            bounds.Height = Layout.OuterBounds.Height;
        } else if (Resolved[i].Delegate.LayoutMode == PRLM_Horizontal) {
            if (!bHasHorizontalLayer || lastHorizontalLayer != Resolved[i].Delegate.Layer) {
                cursorX = Layout.ContentBounds.X;
                horizontalCount = 0.0;
                lastHorizontalLayer = Resolved[i].Delegate.Layer;
                bHasHorizontalLayer = true;
            }
            elementWidth = FMin(Resolved[i].ArrangedWidth, FMax(0.0,
                Layout.ContentBounds.X + Layout.ContentBounds.Width - cursorX));
            elementHeight = FMin(Resolved[i].DesiredSize.Height, Layout.ContentBounds.Height);
            bounds.X = cursorX;
            bounds.Y = Layout.ContentBounds.Y + FMax(0.0, (Layout.ContentBounds.Height - elementHeight) * 0.5);
            bounds.Width = elementWidth;
            bounds.Height = elementHeight;
            cursorX += elementWidth;
            horizontalCount += 1.0;
            if (HasNextHorizontal(Resolved, Layout, i + 1, Resolved[i].Delegate.Layer)) {
                cursorX += FMax(0.0, Resolved[i].Delegate.SpacingAfter) + ElementSpacing;
            }
        } else if (Resolved[i].Delegate.bAffectsDesiredSize) {
            bounds.Width = FMin(bounds.Width, Resolved[i].DesiredSize.Width);
            bounds.Height = FMin(bounds.Height, Resolved[i].DesiredSize.Height);
        }
        Layout.Elements[i].Bounds = bounds;
    }

    bInOperation = false;
    return true;
}

function bool RenderArranged(
    Canvas C,
    BTPlayerRenderTypes.sPlayerRenderContext Context,
    BTPlayerRenderTypes.sPlayerRenderLayout Layout)
{
    local int i, index;
    local BTPlayerRenderTypes.sRenderLayout callbackLayout;
    local BTPlayerRepresentation.sBTPlayerRepresentationCanvasState canvasState;
    local BTRenderDelegate D;

    if (bInOperation || C == none || Layout.RegistryRevision != Revision
        || Layout.ElementCount < 0 || Layout.ElementCount > MaxContributors) {
        return false;
    }
    bInOperation = true;
    callbackLayout.OuterBounds = Layout.OuterBounds;
    callbackLayout.ContentBounds = Layout.ContentBounds;
    for (i = 0; i < Layout.ElementCount; ++i) {
        if (!Layout.Elements[i].bVisible) {
            continue;
        }
        index = Layout.Elements[i].ContributorIndex;
        if (index < 0 || index >= Contributors.Length) {
            continue;
        }
        D = Contributors[index];
        if (D == none || !D.bHasRenderCallback) {
            continue;
        }
        callbackLayout.ElementBounds = Layout.Elements[i].Bounds;
        class'BTPlayerRepresentation'.static.SaveCanvasState(C, canvasState);
        D.OnRender(C, Context, callbackLayout);
        class'BTPlayerRepresentation'.static.RestoreCanvasState(C, canvasState);
    }
    bInOperation = false;
    return true;
}

private function CalculateRequired(
    sResolvedContributor Resolved[32],
    BTPlayerRenderTypes.sPlayerRenderLayout Layout,
    out float ForegroundWidth,
    out float ForegroundHeight,
    float AbsoluteMinimumWidth,
    float AbsoluteMinimumHeight,
    float PaddingLeft,
    float PaddingTop,
    float PaddingRight,
    float PaddingBottom,
    float BackgroundMinimumWidth,
    float BackgroundMinimumHeight,
    out float SpacingTotal,
    out float HorizontalCount,
    out float RequiredWidth,
    out float RequiredHeight)
{
    local int i;
    local float absoluteWidth, absoluteHeight, width, height;
    local float horizontalWidth, horizontalHeight, maximumHorizontalWidth, maximumHorizontalHeight;
    local BTPlayerRenderTypes.EPlayerRenderLayer horizontalLayer;
    local bool bHasHorizontalLayer;
    local BTRenderDelegate previousHorizontal;

    ForegroundWidth = 0.0;
    ForegroundHeight = 0.0;
    absoluteWidth = AbsoluteMinimumWidth;
    absoluteHeight = AbsoluteMinimumHeight;
    SpacingTotal = 0.0;
    HorizontalCount = 0.0;
    previousHorizontal = none;
    horizontalWidth = 0.0;
    horizontalHeight = 0.0;
    bHasHorizontalLayer = false;
    for (i = 0; i < Layout.ElementCount; ++i) {
        if (!Resolved[i].bVisible || Resolved[i].Delegate.Layer == PRL_Background) {
            continue;
        }
        if (Resolved[i].Delegate.Layer == PRL_Overlay && !Resolved[i].Delegate.bAffectsDesiredSize) {
            continue;
        }
        if (Resolved[i].Delegate.LayoutMode == PRLM_Horizontal) {
            if (!bHasHorizontalLayer || horizontalLayer != Resolved[i].Delegate.Layer) {
                if (bHasHorizontalLayer) {
                    maximumHorizontalWidth = FMax(maximumHorizontalWidth, horizontalWidth);
                    maximumHorizontalHeight = FMax(maximumHorizontalHeight, horizontalHeight);
                }
                horizontalLayer = Resolved[i].Delegate.Layer;
                horizontalWidth = 0.0;
                horizontalHeight = 0.0;
                HorizontalCount = 0.0;
                previousHorizontal = none;
                bHasHorizontalLayer = true;
            }
            if (HorizontalCount > 0.0) {
                horizontalWidth += ElementSpacing + FMax(0.0, previousHorizontal.SpacingAfter);
                if (horizontalLayer == PRL_Foreground) {
                    SpacingTotal += ElementSpacing + FMax(0.0, previousHorizontal.SpacingAfter);
                }
            }
            horizontalWidth += Resolved[i].DesiredSize.Width;
            horizontalHeight = FMax(horizontalHeight, Resolved[i].DesiredSize.Height);
            HorizontalCount += 1.0;
            previousHorizontal = Resolved[i].Delegate;
        } else if (Resolved[i].Delegate.bAffectsDesiredSize) {
            absoluteWidth = FMax(absoluteWidth, Resolved[i].DesiredSize.Width);
            absoluteHeight = FMax(absoluteHeight, Resolved[i].DesiredSize.Height);
        }
    }
    if (bHasHorizontalLayer) {
        maximumHorizontalWidth = FMax(maximumHorizontalWidth, horizontalWidth);
        maximumHorizontalHeight = FMax(maximumHorizontalHeight, horizontalHeight);
    }
    ForegroundWidth = maximumHorizontalWidth;
    ForegroundHeight = maximumHorizontalHeight;
    width = FMax(maximumHorizontalWidth, absoluteWidth);
    height = FMax(maximumHorizontalHeight, absoluteHeight);
    RequiredWidth = FMax(width + PaddingLeft + PaddingRight, BackgroundMinimumWidth);
    RequiredHeight = FMax(height + PaddingTop + PaddingBottom, BackgroundMinimumHeight);
}

private function bool HasNextHorizontal(
    sResolvedContributor Resolved[32],
    BTPlayerRenderTypes.sPlayerRenderLayout Layout,
    int StartIndex,
    BTPlayerRenderTypes.EPlayerRenderLayer Layer)
{
    local int i;

    for (i = StartIndex; i < Layout.ElementCount; ++i) {
        if (Resolved[i].bVisible && Resolved[i].Delegate.Layer != PRL_Background
            && Resolved[i].Delegate.Layer == Layer
            && Resolved[i].Delegate.LayoutMode == PRLM_Horizontal) {
            return true;
        }
    }
    return false;
}

private function int FindLowestOptional(
    sResolvedContributor Resolved[32],
    BTPlayerRenderTypes.sPlayerRenderLayout Layout)
{
    local int i, selected;

    selected = -1;
    for (i = 0; i < Layout.ElementCount; ++i) {
        if (!Resolved[i].bVisible || !Resolved[i].Delegate.bOptional) {
            continue;
        }
        if (selected < 0 || Resolved[i].Delegate.LayoutPriority
            < Resolved[selected].Delegate.LayoutPriority) {
            selected = i;
        }
    }
    return selected;
}

private function bool ComesBefore(BTRenderDelegate A, BTRenderDelegate B)
{
    if (int(A.Layer) != int(B.Layer)) {
        return int(A.Layer) < int(B.Layer);
    }
    return A.Priority < B.Priority;
}

private function SortContributors()
{
    local int i, j;
    local BTRenderDelegate moving;

    for (i = 1; i < Contributors.Length; ++i) {
        moving = Contributors[i];
        j = i;
        while (j > 0 && ComesBefore(moving, Contributors[j - 1])) {
            Contributors[j] = Contributors[j - 1];
            --j;
        }
        Contributors[j] = moving;
    }
}

defaultproperties
{
    ElementSpacing=3.0
}
