//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTStaticUtils extends Object;

final static function Color MakeColor( optional byte r, optional byte g, optional byte b, optional byte a )
{
    local Color c;

    c.r = r;
    c.g = g;
    c.b = b;
    c.a = a;
    return c;
}

final static function Color Lighten( Color c, float pct )
{
    pct = 1.0 + pct/100.0f;
    return MakeColor( c.R*pct, c.G*pct, c.B*pct, c.A );
}

final static function Color Darken( Color c, float pct )
{
    pct = 1.0 - pct/100.0f;
    return MakeColor( c.R*pct, c.G*pct, c.B*pct, c.A );
}

final static function string FitMessageText(Canvas C, string text, float width, optional bool bAppendEllipsis)
{
    local float textWidth, textHeight;
    local string candidate;

    if (C == none || width <= 0 || text == "") {
        return "";
    }

    C.StrLen(text, textWidth, textHeight);
    if (textWidth <= width && !bAppendEllipsis) {
        return text;
    }

    candidate = text;
    while (Len(candidate) > 0) {
        if (bAppendEllipsis || textWidth > width) {
            C.StrLen(candidate $ "...", textWidth, textHeight);
            if (textWidth <= width) {
                return candidate $ "...";
            }
        } else {
            return candidate;
        }

        candidate = Left(candidate, Len(candidate) - 1);
    }

    if (bAppendEllipsis) {
        C.StrLen("...", textWidth, textHeight);
        if (textWidth <= width) {
            return "...";
        }
    }

    return "";
}