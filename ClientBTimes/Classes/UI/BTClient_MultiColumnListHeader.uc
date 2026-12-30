class BTClient_MultiColumnListHeader extends GUIMultiColumnListHeader;

var() array<Material> HeadingIcons;
var() int MedalStackColumn;
var private GUIToolTip ColumnToolTip;

function InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    SetTooltip(ColumnToolTip);
}

private function string GetHoveredColumnHint()
{
    local int i;
    local float columnOffset;

    if (MyList == none || !IsInBounds() || SizingCol >= 0) {
        return "";
    }

    columnOffset = Controller.MouseX - ActualLeft();
    for (i = 0; i < MyList.ColumnWidths.Length; ++i) {
        if (columnOffset < MyList.ColumnWidths[i]) {
            if (i < MyList.ColumnHeadingHints.Length) {
                return MyList.ColumnHeadingHints[i];
            }
            break;
        }
        columnOffset -= MyList.ColumnWidths[i];
    }

    return "";
}

private function GUIToolTip BeginColumnTooltip()
{
    local string columnHint;

    columnHint = GetHoveredColumnHint();
    if (columnHint == "") {
        return none;
    }

    SetToolTipText(columnHint);
    return ToolTip.EnterArea();
}

private function bool UpdateColumnTooltip(GUIComponent sender)
{
    local string columnHint;

    columnHint = GetHoveredColumnHint();
    if (columnHint == "") {
        if (Controller.MouseOver == ToolTip) {
            ToolTip.LeaveArea();
        }
    } else if (Controller.MouseOver != ToolTip || ToolTip.Text != columnHint) {
        SetToolTipText(columnHint);
        Controller.MouseOver = ToolTip.EnterArea();
    }

    return false;
}

function bool InternalOnDraw(Canvas C)
{
    local int i, step;
    local float x, y, columnWidth, width, height, padding, textWidth, measuredWidth, textHeight, iconWidth, iconHeight, arrowY;
    local byte oldStyle;
    local color oldColor;
    local eFontScale headingScale;
    local bool bSorted;
    local bool bTopRecordIcon;
    local Material icon;
    local string heading;

    if (MyList == none) {
        return true;
    }
    x = ActualLeft();
    y = ActualTop();
    height = ActualHeight();
    padding = FClamp(height*0.24, 4.0, 8.0) + 2.0;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    for (i = 0; i < MyList.ColumnWidths.Length; ++i) {
        columnWidth = MyList.ColumnWidths[i];
        width = columnWidth;
        if (i + 1 < MyList.ColumnWidths.Length) {
            width -= 2.0;
        }
        if (width <= 0.0) {
            x += FMax(0.0, columnWidth);
            continue;
        }
        bSorted = MyList.SortColumn == i;
        C.Style = 1;
        C.DrawColor = #0x0C2A42FF;
        if (bSorted) {
            C.DrawColor = #0x16445EFF;
        }
        C.SetPos(x, y);
        C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
        C.DrawColor = #0x28516AFF;
        if (bSorted) {
            C.DrawColor = #0x71C9E8FF;
        }
        C.SetPos(x, y + height - 2);
        C.DrawTile(Texture'Engine.WhiteTexture', width, 2, 0, 0, 1, 1);

        textWidth = width - 2.0*padding;
        icon = none;
        if (i < HeadingIcons.Length) {
            icon = HeadingIcons[i];
        }
        if (i == MedalStackColumn && i < MyList.ColumnHeadings.Length) {
            Style.TextSize(C, MSAT_Blurry, MyList.ColumnHeadings[i], measuredWidth, textHeight, FNS_Small);
            iconWidth = FMin(48.0, textWidth - measuredWidth - 4.0);
            if (iconWidth >= 24.0) {
                textWidth -= iconWidth + 4.0;
                class'BTStaticUtils'.static.DrawRecordMedals(C, 0x3F, x + padding + textWidth + 4.0,
                    y + 2.0, iconWidth, height - 4.0, class'HUD'.default.WhiteColor, 0, true);
            }
        } else if (icon != none && icon.MaterialVSize() > 0) {
            iconHeight = FMin(20.0, height - 4.0);
            bTopRecordIcon = icon == Texture'TopRecordIcon';
            if (bTopRecordIcon) {
                iconWidth = iconHeight*116.0/75.0;
            } else {
                iconWidth = iconHeight*icon.MaterialUSize()/icon.MaterialVSize();
            }
            if (textWidth > iconWidth + 14.0 && iconHeight > 0.0) {
                textWidth -= iconWidth + 4.0;
                C.Style = 5;
                C.DrawColor = class'HUD'.default.WhiteColor;
                if (bTopRecordIcon) {
                    C.SetPos(x + padding + textWidth + 4.0, y + (height - iconHeight)*0.5);
                    C.DrawTile(icon, iconWidth, iconHeight, 6, 27, 116, 75);
                } else {
                    C.SetPos(x + padding + textWidth + 4.0, y + (height - iconHeight)*0.5);
                    C.DrawTile(icon, iconWidth, iconHeight, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
                }
            }
        }
        if (i < MyList.ColumnHeadings.Length && textWidth > 0.0) {
            heading = MyList.ColumnHeadings[i];
            headingScale = FontScale;
            Style.TextSize(C, MSAT_Blurry, heading, measuredWidth, textHeight, headingScale);
            if (measuredWidth > textWidth && headingScale > FNS_Small) {
                headingScale = FNS_Small;
                Style.TextSize(C, MSAT_Blurry, heading, measuredWidth, textHeight, headingScale);
            }
            if (bSorted && measuredWidth + 13.0 <= textWidth) {
                textWidth -= 13.0;
                C.Style = 1;
                C.DrawColor = #0x9DE2F6FF;
                for (step = 0; step < 3; ++step) {
                    arrowY = y + height*0.5 + step - 1;
                    if (MyList.SortDescending) {
                        arrowY = y + height*0.5 - step + 1;
                    }
                    C.SetPos(x + padding + textWidth + 7.0 - step, arrowY);
                    C.DrawTile(Texture'Engine.WhiteTexture', 1 + 2*step, 1, 0, 0, 1, 1);
                }
            }
            Style.DrawText(C, MSAT_Blurry, x + padding, y, textWidth, height, TXTA_Left, heading, headingScale);
        }
        x += columnWidth;
    }
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    MedalStackColumn=-1
    Begin Object Class=GUIToolTip Name=oColumnToolTip
        bMultiLine=true
    End Object
    ColumnToolTip=oColumnToolTip
    OnBeginTooltip=BeginColumnTooltip
    OnHover=UpdateColumnTooltip
	StyleName="BTSectionHeaderTop"
	OnDraw=InternalOnDraw
	FontScale=FNS_Medium
}
