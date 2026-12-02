// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTLegacyRecentRecords extends Object
    dependson(BTClient_ClientReplication)
    dependson(BTServer_RecentRecordsData);

static final function Import(
    BTRecentRecordsDataManager manager,
    BTServer_PlayersData players,
    array<string> legacyTopRecords)
{
    local int i, j;
    local string mapName;
    local float recordTime;
    local BTClient_ClientReplication.sRecentRecordRow row;
    local array<BTClient_ClientReplication.sRecentRecordRow> topRows;

    if (manager == none || players == none || !manager.NeedsLegacyImport()) {
        return;
    }

    for (i = 0; i < players.Player.Length; ++i) {
        for (j = 0; j < players.Player[i].RecentSetRecords.Length; ++j) {
            if (ParseMapAndTime(StripColorCodes(players.Player[i].RecentSetRecords[j]), mapName, recordTime)) {
                manager.AddRecentSetRecordToPlayer(i + 1, mapName, recordTime);
            }
        }
    }

    for (i = 0; i < legacyTopRecords.Length; ++i) {
        if (ParseTopRecord(legacyTopRecords[i], row)) {
            topRows[topRows.Length] = row;
        }
    }

    manager.ImportLegacyTopRecords(topRows);
    manager.FinishLegacyImport();
}

static final function ImportLostRecords(BTRecentRecordsDataManager manager, BTServer_PlayersData players)
{
    local int i, j;
    local string text;
    local BTServer_RecentRecordsData.sLostRecord row, emptyRow;

    if (manager == none || players == none || !manager.NeedsLegacyLostImport()) {
        return;
    }

    for (i = 0; i < players.Player.Length; ++i) {
        for (j = 0; j < players.Player[i].RecentLostRecords.Length; ++j) {
            text = TrimSpaces(StripColorCodes(players.Player[i].RecentLostRecords[j]));
            if (text == "") {
                continue;
            }

            row = emptyRow;
            ParseLostRecord(text, row);
            manager.AddLostRecord(i + 1, row);
        }
    }

    manager.FinishLegacyLostImport();
}

private static function ParseLostRecord(string text, out BTServer_RecentRecordsData.sLostRecord row)
{
    local int separator, holderPosition, length;
    local string timeText, mapName;
    local float timeGained;

    length = Len(text);
    while (separator < length && Asc(Mid(text, separator, 1)) > 32) {
        ++separator;
    }
    timeText = Left(text, separator);
    if (Left(timeText, 1) == "-" || Left(timeText, 1) == "+") {
        timeText = Mid(timeText, 1);
    }
    if (!ParseTime(timeText, timeGained)) {
        return;
    }

    mapName = TrimSpaces(Mid(text, separator));
    // The old holder display described the previous lead, so the new holder is unknown.
    holderPosition = InStr(mapName, " by ");
    if (holderPosition >= 0) {
        mapName = TrimSpaces(Left(mapName, holderPosition));
    } else if (Right(mapName, 3) == " by") {
        mapName = TrimSpaces(Left(mapName, Len(mapName) - 3));
    }

    row.MapName = mapName;
    row.TimeGained = timeGained;
}

private static function bool ParseTopRecord(string text, out BTClient_ClientReplication.sRecentRecordRow row)
{
    local int offset, byPosition;
    local string playerName;

    text = StripColorCodes(text);
    byPosition = InStr(text, " by ");
    while (byPosition != -1) {
        offset += byPosition;
        if (ParseMapAndTime(Left(text, offset), row.MapName, row.RecordTime)) {
            playerName = TrimSpaces(Mid(text, offset + 4));
            if (playerName == "") {
                return false;
            }

            row.Rank = 1;
            row.PlayerName = playerName;
            row.RecordedAt = 0;
            return true;
        }

        offset += 4;
        byPosition = InStr(Mid(text, offset), " by ");
    }

    return false;
}

private static function bool ParseMapAndTime(string text, out string mapName, out float recordTime)
{
    local int separator;

    text = TrimSpaces(text);
    separator = Len(text) - 1;
    while (separator >= 0 && Asc(Mid(text, separator, 1)) > 32) {
        --separator;
    }
    if (separator <= 0 || !ParseTime(Mid(text, separator + 1), recordTime)) {
        return false;
    }

    mapName = TrimSpaces(Left(text, separator));
    return mapName != "";
}

private static function bool ParseTime(string text, out float recordTime)
{
    local int i, character, whole, digits, fractionDigits, separators;
    local bool bAfterPoint;
    local float elapsed, fraction, place;

    place = 0.1;
    for (i = 0; i < Len(text); ++i) {
        character = Asc(Mid(text, i, 1));
        if (character >= 48 && character <= 57) {
            if (bAfterPoint) {
                ++fractionDigits;
                fraction += (character - 48)*place;
                place *= 0.1;
            } else {
                ++digits;
                if (digits > 9) {
                    return false;
                }
                whole = whole*10 + character - 48;
            }
        } else if (character == 46 && digits > 0 && !bAfterPoint) {
            bAfterPoint = true;
        } else if (character == 58 && !bAfterPoint && digits > 0 && separators < 2) {
            if (separators > 0 && whole >= 60) {
                return false;
            }

            elapsed = (elapsed + whole)*60.0;
            whole = 0;
            digits = 0;
            ++separators;
        } else {
            return false;
        }
    }

    if (digits == 0 || (bAfterPoint && fractionDigits == 0) || (separators > 0 && whole >= 60)) {
        return false;
    }

    recordTime = elapsed + whole + fraction;
    return recordTime > 0.0;
}

private static function string StripColorCodes(string text)
{
    local int escape;

    escape = InStr(text, Chr(27));
    while (escape != -1) {
        text = Left(text, escape) $ Mid(text, escape + 4);
        escape = InStr(text, Chr(27));
    }

    return text;
}

private static function string TrimSpaces(string text)
{
    local int start, end;

    end = Len(text);
    while (start < end && Asc(Mid(text, start, 1)) <= 32) {
        ++start;
    }
    while (end > start && Asc(Mid(text, end - 1, 1)) <= 32) {
        --end;
    }

    return Mid(text, start, end - start);
}
