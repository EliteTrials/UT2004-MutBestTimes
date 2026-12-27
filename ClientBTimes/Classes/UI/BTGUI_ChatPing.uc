class BTGUI_ChatPing extends Object
    dependson(BTGUI_RecordRankingsReplicationInfo)
    dependson(BTClient_ClientReplication);

static final function Send(GUIComponent source, string message)
{
    message = class'GUIComponent'.static.StripColorCodes(message);
    message = Repl(message, "|", " / ");
    if (message != "") {
        source.PlayerOwner().Say(message);
    }
}

static final function string RankingPing(GUIMultiColumnList list, int index)
{
    local BTGUI_RecentRecordsList recent;
    local BTClient_ClientReplication.sRecentRecordRow entry;
    local BTGUI_PlayerRankingsReplicationInfo players;
    local BTGUI_RecordRankingsReplicationInfo records;
    local BTGUI_RecordRankingsReplicationInfo.sRecordRank row;
    local BTClient_ClientReplication client;
    local string period, timeText;

    if (index < 0 || index >= list.ItemCount) {
        return "";
    }
    recent = BTGUI_RecentRecordsList(list);
    if (recent != none) {
        if (recent.GetRecordAt(index, entry)) {
            return "[Recent #" $ entry.Rank $ "]" @ entry.PlayerName @ "-"
                @ class'BTClient_Interaction'.static.FormatTimeCompact(entry.RecordTime) @ "on" @ entry.MapName;
        }
        return "";
    }

    if (index >= list.SortData.Length) {
        return "";
    }
    index = list.SortData[index].SortItem;
    if (index < 0) {
        return "";
    }
    if (BTGUI_PlayerRankingsMultiColumnList(list) != none) {
        players = BTGUI_PlayerRankingsMultiColumnList(list).Rankings;
        if (players == none || index >= players.PlayerRanks.Length) {
            return "";
        }
        period = class'BTGUI_PlayerRankingsScoreboard'.default.RankingCategories[players.RanksId];
        return "[" $ period @ "#" $ (index + 1) $ "]" @ players.PlayerRanks[index].Name
            @ "- Rating" @ players.PlayerRanks[index].Points @ "-" @ players.PlayerRanks[index].Stars @ "stars";
    }
    if (BTGUI_RecordRankingsMultiColumnList(list) == none) {
        return "";
    }
    client = BTGUI_RecordRankingsMultiColumnList(list).CRI;
    if (client == none || client.RecordsPRI == none || index >= client.RecordsPRI.RecordRanks.Length) {
        return "";
    }
    records = client.RecordsPRI;
    row = records.RecordRanks[index];
    timeText = class'BTClient_Interaction'.static.FormatTimeCompact(row.Time);
    switch (records.RecordsSource) {
        case "Map":
            return "[Record #" $ (index + 1) $ "]" @ row.Name @ "-" @ timeText @ "on" @ records.RecordsQuery;
        case "Player":
            return "[Record #" $ row.RankId $ "]" @ records.RecordsQuery @ "-" @ timeText @ "on" @ row.Name;
        case "Levels":
            return "[Level]" @ row.Name @ "-" @ Eval(row.Other1 > 0, "Top time" @ timeText, "No records");
    }
    return "";
}
