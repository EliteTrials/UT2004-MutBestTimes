// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTUnixTime extends Object;

const SecondsPerDay = 86400;
const EpochDay = 719468;
const LastDay = 49710;

// Convert calendar dates at midnight UTC. Zero denotes an unknown timestamp.
static final function int FromDate(int year, int month, int day)
{
    local int adjustedMonth, days;

    if (year < 1970 || year > 2106 || month < 1 || month > 12 || day < 1 || day > 31) {
        return 0;
    }

    adjustedMonth = (month + 9) % 12;
    year -= adjustedMonth/10;
    days = 365*year + year/4 - year/100 + year/400 + (adjustedMonth*306 + 5)/10 + day - 1 - EpochDay;
    if (days < 0 || days > LastDay) {
        return 0;
    }
    return days*SecondsPerDay;
}

static final function int FromLevelDate(LevelInfo currentLevel)
{
    return FromDate(currentLevel.Year, currentLevel.Month, currentLevel.Day);
}

static final function int FromLevelClock(LevelInfo currentLevel, int utcOffsetMinutes)
{
    return FromLevelDate(currentLevel) + currentLevel.Hour*3600
        + (currentLevel.Minute - utcOffsetMinutes)*60 + currentLevel.Second;
}

static final function int ImportPackedDate(int packedDate)
{
    return FromDate(packedDate >>> 16, (packedDate >>> 8) & 255, packedDate & 255);
}

static final function int GetUnixDay(int timestamp)
{
    // Divide the unsigned timestamp without losing precision after the signed 2038 rollover.
    return ((timestamp >>> 1)/43200);
}

static final function ToDate(int timestamp, out int year, out int month, out int day)
{
    local int days, era, dayOfEra, yearOfEra, dayOfYear, adjustedMonth;

    days = GetUnixDay(timestamp) + EpochDay;
    era = days/146097;
    dayOfEra = days - era*146097;
    yearOfEra = (dayOfEra - dayOfEra/1460 + dayOfEra/36524 - dayOfEra/146096)/365;
    year = yearOfEra + era*400;
    dayOfYear = dayOfEra - (365*yearOfEra + yearOfEra/4 - yearOfEra/100);
    adjustedMonth = (5*dayOfYear + 2)/153;
    day = dayOfYear - (153*adjustedMonth + 2)/5 + 1;
    month = (adjustedMonth + 2) % 12 + 1;
    if (month < 3) {
        ++year;
    }
}
