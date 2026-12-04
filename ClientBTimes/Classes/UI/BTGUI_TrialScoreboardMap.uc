// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_TrialScoreboardMap extends GUIComponent;

var private const Color PanelColor, HeaderColor, TextColor, DetailColor;

static final function float DrawMapCard(
    Canvas C,
    PlayerController player,
    float left,
    float top,
    float width,
    float maxHeight,
    float scale,
    float inset,
    float verticalInset)
{
    local LevelInfo levelInfo;
    local Material preview;
    local Font oldFont, mapFont, authorFont;
    local Color oldColor;
    local byte oldStyle;
    local string mapName, author;
    local float labelWidth, lineHeight, authorHeight, headerHeight, bodyHeight, height, unused;
    local float uSize, vSize, imageScale, imageWidth, imageHeight;

    if (player == none || width <= 0.0 || maxHeight <= 0.0) {
        return 0.0;
    }

    if (scale <= 0.0) {
        scale = 1.0;
    }
    levelInfo = player.Level;
    mapName = string(levelInfo.Outer.Name);
    if (levelInfo.Author != "" && !(levelInfo.Author ~= class'LevelInfo'.default.Author)) {
        author = "Map by" @ levelInfo.Author;
    }

    oldFont = C.Font;
    mapFont = class'BTClient_Interaction'.static.GetScreenFont(C, scale);
    C.Font = mapFont;
    C.TextSize("MAP", labelWidth, lineHeight);
    headerHeight = lineHeight + 2*verticalInset;
    bodyHeight = lineHeight + 2*inset;
    if (author != "") {
        authorFont = class'BTClient_Resources'.static.GetHUDTextFont(
            class'BTClient_Interaction'.static.GetFontSize(C), scale, 1
        );
        C.Font = authorFont;
        C.TextSize("Ag", unused, authorHeight);
        C.Font = mapFont;
        if (headerHeight + bodyHeight + authorHeight + verticalInset <= maxHeight) {
            bodyHeight += authorHeight + verticalInset;
        } else {
            author = "";
        }
    }
    height = headerHeight + bodyHeight;
    if (height > maxHeight) {
        C.Font = oldFont;
        return 0.0;
    }

    preview = levelInfo.Screenshot;
    if (preview != none && maxHeight - height >= 64.0*scale + inset) {
        uSize = FMax(1.0, preview.MaterialUSize());
        vSize = FMax(1.0, preview.MaterialVSize());
        imageScale = FMin(FMax(0.0, width - 2.0*inset)/uSize,
            FMin(200.0*scale, maxHeight - height - inset)/vSize);
        imageWidth = uSize*imageScale;
        imageHeight = vSize*imageScale;
        height += imageHeight + inset;
    }

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    C.Style = player.ERenderStyle.STY_Alpha;
    C.DrawColor = default.PanelColor;
    C.SetPos(left, top + headerHeight);
    C.DrawTile(Texture'Engine.WhiteTexture', width, height - headerHeight, 0, 0, 1, 1);
    C.DrawColor = default.HeaderColor;
    C.SetPos(left, top);
    C.DrawTile(Texture'Engine.WhiteTexture', width, headerHeight, 0, 0, 1, 1);

    C.DrawColor = default.TextColor;
    C.SetPos(left + (width - labelWidth)*0.5, top + (headerHeight - lineHeight)*0.5);
    C.DrawTextClipped("MAP");
    C.SetPos(left + inset, top + headerHeight + inset);
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, mapName, width - 2.0*inset));
    if (author != "") {
        C.Font = authorFont;
        C.DrawColor = default.DetailColor;
        C.SetPos(left + inset, top + headerHeight + inset + lineHeight + verticalInset);
        C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, author, width - 2.0*inset));
    }
    if (imageHeight > 0.0) {
        C.DrawColor = class'Canvas'.static.MakeColor(255, 255, 255, 220);
        C.SetPos(left + (width-imageWidth)*0.5, top + headerHeight + bodyHeight);
        C.DrawTile(preview, imageWidth, imageHeight, 0, 0, uSize, vSize);
    }

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    return height;
}

defaultproperties
{
    PanelColor=(R=12,G=12,B=18,A=120)
    HeaderColor=(R=22,G=22,B=29,A=158)
    TextColor=(R=235,G=236,B=240,A=255)
    DetailColor=(R=178,G=181,B=189,A=255)
}
