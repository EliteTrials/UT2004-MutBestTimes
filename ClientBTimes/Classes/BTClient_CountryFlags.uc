// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
/*
Third-party flag assets from lipis/flag-icons 7.6.0
Copyright (c) 2013 Panayiotis Lipiridis

The MIT License (MIT)

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/
class BTClient_CountryFlags extends Engine.Resource;

// ISO alpha-2 flags plus Kosovo (XK).

static final function GetCountryFlagSize(float fontHeight, out float flagWidth, out float flagHeight)
{
    flagHeight = FMax(1.0, fontHeight*0.8 - 2.0);
    flagWidth = flagHeight*4f/3f;
}

static final function Texture LoadCountryFlag(string countryCode)
{
    if (countryCode == "") {
        return none;
    }

    countryCode = Caps(countryCode);
    if (countryCode == "UK") {
        countryCode = "GB";
    } else if (countryCode == "TP") {
        countryCode = "TL";
    }

    return Texture(DynamicLoadObject(class'BTClient_CountryFlags'.Outer.Name $ "." $ countryCode, class'Texture', true));
}
