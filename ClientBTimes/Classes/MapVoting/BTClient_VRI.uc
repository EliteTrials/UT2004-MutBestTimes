// Copyright 2026 Eliot Van Uytfanghe and .:..:. All Rights Reserved.
class BTClient_VRI extends VotingReplicationInfo;

const MapVotingPageClass = class'BTClient_MapVotingPage';
const MapVotePageSize = 96;
const MapVoteRowsPerTick = 8;
const MapVoteBytesPerTick = 1200;
const MapVoteProgressRowsPerTick = 64;
const MapVoteRefreshInterval = 0.125;
const MapVoteRequestTimeout = 10.0;

struct MapVoteItem
{
    var int VoteIndex;
    var string MapName, DisplayName;
    var int PlayCentihours, Sequence;
    var bool bEnabled, bHasStats;
    var int RecordCount, SublevelCount;
    var float Tier, BestTime;
    var string HolderName, HolderCountryCode;
    var byte Flags, TierCategory, MedalMask;
    var Color LocalTierTint;
};

struct MapVoteCategory
{
    var byte Id;
    var string Label;
    var int Count, Completed;
    var Color Tint;
};

struct MapVoteQuery
{
    var int ModeIndex, Total;
    var byte CategoryId;
    var bool bFailed;
    var array<int> VoteIndices;
};

struct MapVoteModeCategories
{
    var array<MapVoteCategory> Categories;
    var bool bReady;
};

struct MapVoteHubLevels
{
    var array<MapVoteItem> Items, PendingItems;
    var int HubVoteIndex, RequestId;
    var bool bReady;
};

struct MapVoteHubRequest
{
    var int HubVoteIndex, RequestId, Cursor;
};

var const byte MVF_PersonalBest, MVF_Checkpoint, MVF_DailyTrophy;
var BTClient_ClientReplication CRI;
var int MapVoteItemUpdateSerial;
var int MapVoteTierRequestSerial;
var private array<MapVoteItem> MapVoteItems;
var private array<MapVoteHubLevels> MapVoteHubCache;
var private array<MapVoteQuery> MapVoteQueries;
var private array<MapVoteModeCategories> MapVoteCategories;
var private int CatalogRevision, ActiveModeIndex, PendingQueryIndex, PendingRequestId, NextRequestId;
var private byte ActiveCategoryId;
var private float RequestDeadline, NextMapVoteRefreshAt;
var private bool bMapVoteRowsChanged;
var private bool bCatalogOpen, bNotifyCatalogChanged, bNotifyScoresChanged, bRequestMapVotePage;

var private int ServerCatalogRevision, ServerModeIndex, ServerRequestId, ServerCursor, ServerPageEnd, ServerCategoryCursor;
var private int ServerCategoryBuildCursor;
var private byte ServerCategoryId;
var private bool bServerBuildCategories;
var private array<MapVoteCategory> ServerCategories;
var private array<int> ServerVoteIndices;
// Zero means the row has not been sent. Other values encode its sublevel count plus one.
var private array<int> ServerSentItems;
var private array<MapVoteHubRequest> ServerHubRequests;
var private bool bCatalogRequested;

delegate bool BuildMapVoteItem(BTClient_VRI vri, int voteIndex, out MapVoteItem item);
delegate bool BuildMapVoteSublevel(
    BTClient_VRI vri,
    int hubVoteIndex,
    int sublevelIndex,
    out MapVoteItem item);
delegate bool BuildMapVoteQuery(BTClient_VRI vri, int modeIndex, byte categoryId, out array<int> voteIndices);
delegate bool BuildMapVoteCategories(
    BTClient_VRI vri,
    int modeIndex,
    out array<MapVoteCategory> categories,
    out int cursor,
    int rowBudget);
delegate QueueMapVoteStream(BTClient_VRI vri);
delegate OnMapVoteTierResult(int requestId, string errorText);
delegate OnMapVoteCatalogChanged();
delegate OnMapVoteScoresChanged();

delegate string ApplyMapVoteTier(
    BTClient_VRI vri,
    int voteIndex,
    string mapName,
    float previousTier,
    float newTier)
{
    return "Map tier editing is unavailable.";
}

replication
{
    reliable if (Role < ROLE_Authority)
        ServerRequestMapVotePage, ServerRequestMapVoteSublevels, ServerSendNamedMapVote, ServerSetMapVoteTier;

    // The VRI is owner-only. RPCs outside its own tick must not depend on bNetOwner.
    reliable if (Role == ROLE_Authority)
        ClientInvalidateMapVoteCatalog, ClientBeginMapVotePage, ClientReceiveMapVoteCategory,
        ClientMapVoteCategoriesReady, ClientReceiveMapVoteItem, ClientReceiveMapVoteIndex, ClientFinishMapVotePage,
        ClientReceiveMapVoteSublevel, ClientFinishMapVoteSublevels,
        ClientResetMapVoteScores, ClientInvalidateMapVoteProgress, ClientMapVoteTierResult;
}

simulated function GetServerData()
{
    local int i;

    super.GetServerData();
    // Mode, kick and match setup data still use the inherited queue.
    for (i = TickedReplicationQueue.Length - 1; i >= 0; --i) {
        if (TickedReplicationQueue[i].DataType == REPDATATYPE_MapList
            || TickedReplicationQueue[i].DataType == REPDATATYPE_MapVoteCount) {
            TickedReplicationQueue.Remove(i, 1);
        }
    }
}

function TickedReplication_GameConfig(int index, bool bDedicated)
{
    super.TickedReplication_GameConfig(index, bDedicated);
    if (!bDedicated) {
        bNotifyCatalogChanged = true;
        bRequestMapVotePage = true;
    }
}

simulated function ReceiveGameConfig(VotingHandler.MapVoteGameConfigLite gameConfigItem)
{
    super.ReceiveGameConfig(gameConfigItem);
    bNotifyCatalogChanged = true;
    bRequestMapVotePage = true;
}

simulated event Tick(float deltaTime)
{
    super.Tick(deltaTime);

    if (PendingRequestId != 0 && Level.TimeSeconds >= RequestDeadline) {
        FailMapVotePage();
    }
    if (!bCatalogOpen) {
        return;
    }
    if (bNotifyCatalogChanged || (bMapVoteRowsChanged && Level.TimeSeconds >= NextMapVoteRefreshAt)) {
        bNotifyCatalogChanged = false;
        bMapVoteRowsChanged = false;
        NextMapVoteRefreshAt = Level.TimeSeconds + MapVoteRefreshInterval;
        OnMapVoteCatalogChanged();
    }
    if (bCatalogOpen && bNotifyScoresChanged) {
        bNotifyScoresChanged = false;
        OnMapVoteScoresChanged();
    }
    if (bCatalogOpen && bRequestMapVotePage && PendingRequestId == 0) {
        bRequestMapVotePage = false;
        RequestActiveMapVotePage();
    }
}

simulated function OpenWindow()
{
    local GUIController controller;

    controller = GetController();
    if (controller != none && controller.FindMenuByClass(MapVotingPageClass) == none) {
        controller.OpenMenu(string(MapVotingPageClass));
    }
}

simulated final function OpenMapVoteCatalog(int modeIndex, byte categoryId)
{
    local int queryIndex;

    bCatalogOpen = true;
    ActiveModeIndex = modeIndex;
    ActiveCategoryId = categoryId;
    if (modeIndex < 0 && GameConfig.Length > 0) {
        modeIndex = Clamp(CurrentGameConfig, 0, GameConfig.Length - 1);
    }
    queryIndex = FindMapVoteQuery(modeIndex, categoryId);
    if (queryIndex != -1) {
        MapVoteQueries[queryIndex].bFailed = false;
    }
    bNotifyCatalogChanged = true;
    bNotifyScoresChanged = true;
    bRequestMapVotePage = true;
}

simulated final function CloseMapVoteCatalog()
{
    bCatalogOpen = false;
}

simulated final function GetMapVoteSelection(out int modeIndex, out byte categoryId)
{
    modeIndex = ActiveModeIndex;
    categoryId = ActiveCategoryId;
}

simulated function string GetMapNameString(int index)
{
    if (index >= 0 && index < MapVoteItems.Length) {
        return MapVoteItems[index].MapName;
    }
    return "";
}

simulated final function GetMatchingVoteModes(int mapIndex, out array<int> modes)
{
    local string mapName;
    local int i;

    modes.Length = 0;
    mapName = GetMapNameString(mapIndex);
    if (mapName == "") {
        return;
    }
    for (i = 0; i < GameConfig.Length; ++i) {
        if (class'BTClient_MapVoteMultiColumnList'.static.MatchesVotingMode(mapName, GameConfig[i].Prefix)) {
            modes[modes.Length] = i;
        }
    }
}

simulated final function SendNamedMapVote(int mapIndex, int gameIndex)
{
    local string mapName;

    mapName = GetMapNameString(mapIndex);
    if (mapName != "") {
        ServerSendNamedMapVote(mapIndex, gameIndex, mapName);
    }
}

private final function ServerSendNamedMapVote(int mapIndex, int gameIndex, string mapName)
{
    if (PlayerOwner == none || VH == none || !bMapVote || Level.bLevelChange) {
        return;
    }
    // A catalog row echoes the canonical map name supplied by this server.
    if (mapName == "" || mapIndex < 0 || mapIndex >= VH.MapCount || mapIndex >= VH.MapList.Length
        || mapName != VH.MapList[mapIndex].MapName) {
        PlayerOwner.ClientMessage("The map list changed. Choose a map and vote again.");
        NotifyMapVoteCatalogChanged();
        return;
    }

    super.SendMapVote(mapIndex, gameIndex);
}

function SendMapVote(int mapIndex, int gameIndex)
{
    // An index-only vote cannot be validated against the player's catalog.
    if (PlayerOwner != none) {
        PlayerOwner.ClientMessage("Open the BestTimes map voting menu to vote.");
    }
}

static final function bool IsMapVoteOption(string mapName)
{
    return Left(mapName, 1) == "*" || InStr(Locs(mapName), "-random:") != -1;
}

final function ServerSetMapVoteTier(
    int requestId,
    int voteIndex,
    string mapName,
    float previousTier,
    float newTier)
{
    if (requestId <= 0 || PlayerOwner == none || PlayerOwner.PlayerReplicationInfo == none) {
        return;
    }
    if (!PlayerOwner.PlayerReplicationInfo.bAdmin) {
        ClientMapVoteTierResult(requestId, "Admin login is required.");
        return;
    }
    if (!bMapVote || Level.bLevelChange) {
        ClientMapVoteTierResult(requestId, "Map tier editing is unavailable.");
        return;
    }
    if (!(newTier >= 0.0 && newTier <= 12.0)) {
        ClientMapVoteTierResult(requestId, "Enter a tier from 0 to 12.");
        return;
    }
    ClientMapVoteTierResult(requestId, ApplyMapVoteTier(self, voteIndex, mapName, previousTier, newTier));
}

private simulated final function ClientMapVoteTierResult(int requestId, string errorText)
{
    OnMapVoteTierResult(requestId, errorText);
}

simulated final function bool GetMapVoteItem(int voteIndex, out MapVoteItem item)
{
    if (voteIndex < 0 || voteIndex >= MapVoteItems.Length || MapVoteItems[voteIndex].MapName == "") {
        return false;
    }
    item = MapVoteItems[voteIndex];
    return true;
}

simulated final function RequestMapVoteSublevels(int hubVoteIndex)
{
    local int cacheIndex;

    if (hubVoteIndex < 0 || hubVoteIndex >= MapVoteItems.Length || MapVoteItems[hubVoteIndex].SublevelCount == 0) {
        return;
    }
    cacheIndex = FindMapVoteHubCache(hubVoteIndex);
    if (cacheIndex == -1) {
        cacheIndex = MapVoteHubCache.Length;
        MapVoteHubCache.Length = cacheIndex + 1;
        MapVoteHubCache[cacheIndex].HubVoteIndex = hubVoteIndex;
    } else if (MapVoteHubCache[cacheIndex].bReady || MapVoteHubCache[cacheIndex].RequestId != 0) {
        return;
    }

    ++NextRequestId;
    MapVoteHubCache[cacheIndex].RequestId = NextRequestId;
    ServerRequestMapVoteSublevels(NextRequestId, CatalogRevision, hubVoteIndex);
}

private simulated function int FindMapVoteHubCache(int hubVoteIndex)
{
    local int i;

    for (i = 0; i < MapVoteHubCache.Length; ++i) {
        if (MapVoteHubCache[i].HubVoteIndex == hubVoteIndex) {
            return i;
        }
    }
    return -1;
}

simulated final function bool AreMapVoteSublevelsReady(int hubVoteIndex)
{
    local int cacheIndex;

    cacheIndex = FindMapVoteHubCache(hubVoteIndex);
    return cacheIndex >= 0 && MapVoteHubCache[cacheIndex].bReady;
}

simulated final function int GetMapVoteSublevelCount(int hubVoteIndex)
{
    local int cacheIndex;

    cacheIndex = FindMapVoteHubCache(hubVoteIndex);
    if (cacheIndex == -1) {
        return 0;
    }
    return MapVoteHubCache[cacheIndex].Items.Length;
}

simulated final function bool GetMapVoteSublevel(int hubVoteIndex, int childRow, out MapVoteItem item)
{
    local int cacheIndex;

    cacheIndex = FindMapVoteHubCache(hubVoteIndex);
    if (cacheIndex == -1 || childRow < 0 || childRow >= MapVoteHubCache[cacheIndex].Items.Length) {
        return false;
    }
    item = MapVoteHubCache[cacheIndex].Items[childRow];
    return true;
}

simulated final function Color GetMapVoteTierTint(byte categoryId)
{
    local Color tint;

    if (categoryId > 0 && ActiveModeIndex >= 0 && ActiveModeIndex < MapVoteCategories.Length
        && categoryId < MapVoteCategories[ActiveModeIndex].Categories.Length) {
        tint = MapVoteCategories[ActiveModeIndex].Categories[categoryId].Tint;
    }
    return tint;
}

simulated final function bool GetMapVoteCategories(int modeIndex, out array<MapVoteCategory> categories)
{
    categories.Length = 0;
    if (modeIndex < 0 || modeIndex >= MapVoteCategories.Length || !MapVoteCategories[modeIndex].bReady) {
        return false;
    }
    categories = MapVoteCategories[modeIndex].Categories;
    return true;
}

simulated final function bool GetMapVoteQueryStatus(int modeIndex, byte categoryId, out int received, out int total)
{
    local int queryIndex;

    received = 0;
    total = -1;
    queryIndex = FindMapVoteQuery(modeIndex, categoryId);
    if (queryIndex == -1) {
        return false;
    }
    received = MapVoteQueries[queryIndex].VoteIndices.Length;
    total = MapVoteQueries[queryIndex].Total;
    return total >= 0 && received == total && !MapVoteQueries[queryIndex].bFailed;
}

simulated final function bool GetMapVoteQueryError(int modeIndex, byte categoryId)
{
    local int queryIndex;

    queryIndex = FindMapVoteQuery(modeIndex, categoryId);
    return queryIndex >= 0 && MapVoteQueries[queryIndex].bFailed;
}

simulated final function GetMapVoteQueryIndices(int modeIndex, byte categoryId, out array<int> voteIndices)
{
    local int queryIndex;

    queryIndex = FindMapVoteQuery(modeIndex, categoryId);
    if (queryIndex == -1) {
        voteIndices.Length = 0;
    } else {
        voteIndices = MapVoteQueries[queryIndex].VoteIndices;
    }
}

private simulated function int FindMapVoteQuery(int modeIndex, byte categoryId)
{
    local int i;

    for (i = 0; i < MapVoteQueries.Length; ++i) {
        if (MapVoteQueries[i].ModeIndex == modeIndex && MapVoteQueries[i].CategoryId == categoryId) {
            return i;
        }
    }
    return -1;
}

private simulated function RequestActiveMapVotePage()
{
    local int modeIndex, queryIndex, offset;
    local bool bNeedCategories;

    if (GameConfig.Length == 0 || GameConfig.Length < GameConfigCount) {
        return;
    }
    modeIndex = ActiveModeIndex;
    if (modeIndex < 0 || modeIndex > GameConfig.Length) {
        modeIndex = Clamp(CurrentGameConfig, 0, GameConfig.Length - 1);
    }

    queryIndex = FindMapVoteQuery(modeIndex, ActiveCategoryId);
    if (queryIndex == -1) {
        queryIndex = MapVoteQueries.Length;
        MapVoteQueries.Length = queryIndex + 1;
        MapVoteQueries[queryIndex].ModeIndex = modeIndex;
        MapVoteQueries[queryIndex].CategoryId = ActiveCategoryId;
        MapVoteQueries[queryIndex].Total = -1;
    }
    offset = MapVoteQueries[queryIndex].VoteIndices.Length;
    bNeedCategories = modeIndex >= MapVoteCategories.Length || !MapVoteCategories[modeIndex].bReady;
    if (MapVoteQueries[queryIndex].bFailed || (offset == MapVoteQueries[queryIndex].Total && !bNeedCategories)) {
        return;
    }
    PendingQueryIndex = queryIndex;
    PendingRequestId = ++NextRequestId;
    RequestDeadline = Level.TimeSeconds + MapVoteRequestTimeout;
    ServerRequestMapVotePage(PendingRequestId, CatalogRevision, modeIndex, ActiveCategoryId, offset, bNeedCategories);
}

private simulated function FailMapVotePage()
{
    PendingRequestId = 0;
    MapVoteQueries[PendingQueryIndex].bFailed = true;
    bNotifyCatalogChanged = true;
}

final function ServerRequestMapVotePage(
    int requestId,
    int revision,
    int modeIndex,
    byte categoryId,
    int offset,
    bool bNeedCategories)
{
    local int i;

    if (requestId <= 0 || PlayerOwner == none || VH == none || !bMapVote || Level.bLevelChange
        || modeIndex < 0 || modeIndex > VH.GameConfig.Length || offset < 0) {
        return;
    }
    if (revision != ServerCatalogRevision) {
        ClientInvalidateMapVoteCatalog(ServerCatalogRevision);
        return;
    }
    if (ServerRequestId != 0) {
        ClientFinishMapVotePage(requestId, false);
        return;
    }
    if (modeIndex != ServerModeIndex || categoryId != ServerCategoryId) {
        if (!BuildMapVoteQuery(self, modeIndex, categoryId, ServerVoteIndices)) {
            ServerModeIndex = -1;
            ServerRequestId = 0;
            ClientFinishMapVotePage(requestId, false);
            return;
        }
        ServerModeIndex = modeIndex;
        ServerCategoryId = categoryId;
    }
    if (offset > ServerVoteIndices.Length) {
        ClientFinishMapVotePage(requestId, false);
        return;
    }

    ServerRequestId = requestId;
    ServerCursor = offset;
    ServerPageEnd = Min(offset + MapVotePageSize, ServerVoteIndices.Length);
    ServerCategories.Length = 0;
    ServerCategoryCursor = 0;
    ServerCategoryBuildCursor = 0;
    bServerBuildCategories = bNeedCategories;
    ClientBeginMapVotePage(requestId, ServerVoteIndices.Length);
    QueueMapVoteStream(self);
    if (!bCatalogRequested) {
        bCatalogRequested = true;
        ClientResetMapVoteScores();
        for (i = 0; i < VH.MapVoteCount.Length; ++i) {
            ReceiveMapVoteCount(VH.MapVoteCount[i], false);
            NotifyMapVoteScoreAdded(VH.MapVoteCount[i].MapIndex);
        }
    }
}

private simulated final function ClientResetMapVoteScores()
{
    MapVoteCount.Length = 0;
    bNotifyScoresChanged = true;
}

simulated function ReceiveMapVoteCount(VotingHandler.MapVoteScore score, bool bReply)
{
    local int i;

    for (i = 0; i < MapVoteCount.Length; ++i) {
        if (MapVoteCount[i].MapIndex == score.MapIndex && MapVoteCount[i].GameConfigIndex == score.GameConfigIndex) {
            break;
        }
    }
    if (score.VoteCount > 0 && (i == MapVoteCount.Length || MapVoteCount[i].VoteCount != score.VoteCount)) {
        MapVoteCount[i] = score;
        bNotifyScoresChanged = true;
    } else if (score.VoteCount <= 0 && i < MapVoteCount.Length) {
        MapVoteCount.Remove(i, 1);
        bNotifyScoresChanged = true;
    }
    if (bReply) {
        ReplicationReply();
    }
}

private function ServerRequestMapVoteSublevels(int requestId, int revision, int hubVoteIndex)
{
    local int i;
    local MapVoteHubRequest request;

    if (revision != ServerCatalogRevision || requestId <= 0 || hubVoteIndex < 0
        || hubVoteIndex >= ServerSentItems.Length || ServerSentItems[hubVoteIndex] <= 1) {
        return;
    }
    for (i = 0; i < ServerHubRequests.Length; ++i) {
        if (ServerHubRequests[i].HubVoteIndex == hubVoteIndex) {
            break;
        }
    }
    request.HubVoteIndex = hubVoteIndex;
    request.RequestId = requestId;
    ServerHubRequests[i] = request;
    QueueMapVoteStream(self);
}

// Called for one connection per server tick by the voting handler.
final function bool StreamMapVotePage()
{
    if (PlayerOwner == none || Level.bLevelChange) {
        return false;
    }
    if (ServerRequestId != 0) {
        return StreamRootMapVotePage() || ServerHubRequests.Length > 0;
    }
    return StreamMapVoteSublevels();
}

private function bool StreamRootMapVotePage()
{
    local int rowsRemaining, endIndex, voteIndex, requestId, estimatedBytes, bytesRemaining;

    if (bServerBuildCategories) {
        bServerBuildCategories = !BuildMapVoteCategories(
            self, ServerModeIndex, ServerCategories, ServerCategoryBuildCursor, MapVoteProgressRowsPerTick);
        if (bServerBuildCategories && ServerCategories.Length == 0) {
            requestId = ServerRequestId;
            ServerRequestId = 0;
            ClientFinishMapVotePage(requestId, false);
            return false;
        }
        if (bServerBuildCategories && ServerCursor == ServerPageEnd) {
            // This slice did work but has no rows to extend the client's request deadline.
            ClientBeginMapVotePage(ServerRequestId, ServerVoteIndices.Length);
        }
    }

    rowsRemaining = MapVoteRowsPerTick;
    bytesRemaining = MapVoteBytesPerTick;
    if (!bServerBuildCategories && ServerCategories.Length > 0) {
        while (ServerCategoryCursor < ServerCategories.Length && rowsRemaining > 0 && bytesRemaining > 0) {
            bytesRemaining -= 32 + 2*Len(ServerCategories[ServerCategoryCursor].Label);
            ClientReceiveMapVoteCategory(ServerRequestId, ServerModeIndex, ServerCategories[ServerCategoryCursor++]);
            --rowsRemaining;
        }
        if (ServerCategoryCursor == ServerCategories.Length) {
            ServerCategories.Length = 0;
            ClientMapVoteCategoriesReady(ServerRequestId, ServerModeIndex);
        }
    }

    endIndex = Min(ServerCursor + rowsRemaining, ServerPageEnd);
    while (ServerCursor < endIndex && bytesRemaining > 0) {
        voteIndex = ServerVoteIndices[ServerCursor++];
        if (voteIndex < ServerSentItems.Length && ServerSentItems[voteIndex] != 0) {
            ClientReceiveMapVoteIndex(ServerRequestId, voteIndex);
            bytesRemaining -= 16;
        } else {
            if (!SendMapVoteItem(ServerRequestId, voteIndex, estimatedBytes)) {
                requestId = ServerRequestId;
                ServerRequestId = 0;
                ClientFinishMapVotePage(requestId, false);
                return false;
            }
            bytesRemaining -= estimatedBytes;
        }
    }

    if (ServerCursor == ServerPageEnd && !bServerBuildCategories && ServerCategories.Length == 0) {
        requestId = ServerRequestId;
        ServerRequestId = 0;
        ClientFinishMapVotePage(requestId, true);
        return false;
    }
    return true;
}

private function bool SendMapVoteItem(int requestId, int voteIndex, optional out int estimatedBytes)
{
    local MapVoteItem item;

    if (!BuildMapVoteItem(self, voteIndex, item)) {
        return false;
    }
    estimatedBytes = GetMapVoteItemBytes(item);
    ServerSentItems[voteIndex] = item.SublevelCount + 1;
    ClientReceiveMapVoteItem(requestId, ServerCatalogRevision, item);
    return true;
}

private function bool StreamMapVoteSublevels()
{
    local MapVoteHubRequest request;
    local MapVoteItem item;
    local int childCount, rowsRemaining, bytesRemaining;

    if (ServerHubRequests.Length == 0) {
        return false;
    }
    request = ServerHubRequests[0];
    childCount = ServerSentItems[request.HubVoteIndex] - 1;
    rowsRemaining = MapVoteRowsPerTick;
    bytesRemaining = MapVoteBytesPerTick;
    while (request.Cursor < childCount && rowsRemaining > 0 && bytesRemaining > 0) {
        if (BuildMapVoteSublevel(self, request.HubVoteIndex, request.Cursor, item)) {
            ClientReceiveMapVoteSublevel(request.RequestId, ServerCatalogRevision, item);
            bytesRemaining -= GetMapVoteItemBytes(item);
        }
        ++request.Cursor;
        --rowsRemaining;
    }
    if (request.Cursor >= childCount) {
        ServerHubRequests.Remove(0, 1);
        ClientFinishMapVoteSublevels(request.RequestId, ServerCatalogRevision, request.HubVoteIndex);
    } else {
        ServerHubRequests[0].Cursor = request.Cursor;
    }
    return ServerHubRequests.Length > 0;
}

private function int GetMapVoteItemBytes(MapVoteItem item)
{
    // Budget conservatively for UTF-16 strings and RPC overhead.
    return 68 + 2*(Len(item.MapName) + Len(item.DisplayName) + Len(item.HolderName) + Len(item.HolderCountryCode));
}

final function NotifyMapVoteScoreAdded(int voteIndex)
{
    if (bCatalogRequested && voteIndex >= 0
        && (voteIndex >= ServerSentItems.Length || ServerSentItems[voteIndex] == 0)) {
        SendMapVoteItem(0, voteIndex);
    }
}

final function NotifyMapVoteItemChanged(int voteIndex)
{
    if (voteIndex >= 0 && voteIndex < ServerSentItems.Length && ServerSentItems[voteIndex] != 0) {
        SendMapVoteItem(0, voteIndex);
    }
}

final function NotifyMapVoteIdentityChanged(BTClient_ClientReplication client)
{
    CRI = client;
    if (bCatalogRequested) {
        NotifyMapVoteCatalogChanged();
    }
}

final function NotifyMapVoteProgressChanged()
{
    if (!bCatalogRequested) {
        return;
    }
    ClientInvalidateMapVoteProgress();
    if (ServerRequestId != 0 && (bServerBuildCategories || ServerCategories.Length > 0)) {
        bServerBuildCategories = true;
        ServerCategoryCursor = 0;
        ServerCategoryBuildCursor = 0;
        ServerCategories.Length = 0;
    }
}

private simulated final function ClientInvalidateMapVoteProgress()
{
    local int i;

    for (i = 0; i < MapVoteCategories.Length; ++i) {
        MapVoteCategories[i].bReady = false;
    }
    bRequestMapVotePage = true;
}

final function NotifyMapVoteCatalogChanged()
{
    ++ServerCatalogRevision;
    ServerModeIndex = -1;
    ServerRequestId = 0;
    ServerVoteIndices.Length = 0;
    ServerCategories.Length = 0;
    ServerSentItems.Length = 0;
    ServerHubRequests.Length = 0;
    if (bCatalogRequested) {
        bCatalogRequested = false;
        ClientInvalidateMapVoteCatalog(ServerCatalogRevision);
    }
}

private simulated final function ClientInvalidateMapVoteCatalog(int revision)
{
    if (revision <= CatalogRevision) {
        return;
    }
    CatalogRevision = revision;
    PendingRequestId = 0;
    MapVoteItems.Length = 0;
    MapVoteHubCache.Length = 0;
    MapVoteQueries.Length = 0;
    MapVoteCategories.Length = 0;
    bNotifyCatalogChanged = true;
    bRequestMapVotePage = true;
}

private simulated final function ClientBeginMapVotePage(int requestId, int total)
{
    if (requestId == PendingRequestId) {
        if (MapVoteQueries[PendingQueryIndex].Total != total) {
            MapVoteQueries[PendingQueryIndex].Total = total;
            bNotifyCatalogChanged = true;
        }
        RequestDeadline = Level.TimeSeconds + MapVoteRequestTimeout;
    }
}

private simulated final function ClientReceiveMapVoteCategory(int requestId, int modeIndex, MapVoteCategory category)
{
    local int i;

    if (requestId == PendingRequestId) {
        if (modeIndex >= MapVoteCategories.Length) {
            MapVoteCategories.Length = modeIndex + 1;
        }
        // Each manifest starts with All. Replace partial data left by a retry.
        if (category.Id == 0) {
            MapVoteCategories[modeIndex].Categories.Length = 0;
        }
        i = MapVoteCategories[modeIndex].Categories.Length;
        MapVoteCategories[modeIndex].Categories[i] = category;
        RequestDeadline = Level.TimeSeconds + MapVoteRequestTimeout;
    }
}

private simulated final function ClientMapVoteCategoriesReady(int requestId, int modeIndex)
{
    if (requestId == PendingRequestId && modeIndex < MapVoteCategories.Length) {
        MapVoteCategories[modeIndex].bReady = true;
        bNotifyCatalogChanged = true;
    }
}

private simulated final function ClientReceiveMapVoteItem(int requestId, int revision, MapVoteItem item)
{
    local int cacheIndex;

    if (revision != CatalogRevision || item.VoteIndex < 0) {
        return;
    }
    MapVoteItems[item.VoteIndex] = item;
    if (requestId != 0) {
        ClientReceiveMapVoteIndex(requestId, item.VoteIndex);
    } else {
        cacheIndex = FindMapVoteHubCache(item.VoteIndex);
        if (cacheIndex >= 0) {
            MapVoteHubCache[cacheIndex].bReady = false;
            MapVoteHubCache[cacheIndex].RequestId = 0;
            MapVoteHubCache[cacheIndex].PendingItems.Length = 0;
            if (item.SublevelCount == 0) {
                MapVoteHubCache[cacheIndex].Items.Length = 0;
            }
        }
        bNotifyCatalogChanged = true;
        ++MapVoteItemUpdateSerial;
    }
}

private simulated final function ClientReceiveMapVoteSublevel(int requestId, int revision, MapVoteItem item)
{
    local int cacheIndex, i;

    cacheIndex = FindMapVoteHubCache(item.VoteIndex);
    if (revision != CatalogRevision || cacheIndex == -1 || MapVoteHubCache[cacheIndex].RequestId != requestId) {
        return;
    }
    i = MapVoteHubCache[cacheIndex].PendingItems.Length;
    MapVoteHubCache[cacheIndex].PendingItems.Length = i + 1;
    MapVoteHubCache[cacheIndex].PendingItems[i] = item;
}

private simulated final function ClientFinishMapVoteSublevels(int requestId, int revision, int hubVoteIndex)
{
    local int cacheIndex;

    cacheIndex = FindMapVoteHubCache(hubVoteIndex);
    if (revision != CatalogRevision || cacheIndex == -1 || MapVoteHubCache[cacheIndex].RequestId != requestId) {
        return;
    }
    MapVoteHubCache[cacheIndex].Items = MapVoteHubCache[cacheIndex].PendingItems;
    MapVoteHubCache[cacheIndex].PendingItems.Length = 0;
    MapVoteHubCache[cacheIndex].RequestId = 0;
    MapVoteHubCache[cacheIndex].bReady = true;
    bMapVoteRowsChanged = true;
    ++MapVoteItemUpdateSerial;
}

private simulated final function ClientReceiveMapVoteIndex(int requestId, int voteIndex)
{
    local int i;

    if (requestId != PendingRequestId || requestId == 0) {
        return;
    }
    i = MapVoteQueries[PendingQueryIndex].VoteIndices.Length;
    MapVoteQueries[PendingQueryIndex].VoteIndices[i] = voteIndex;
    RequestDeadline = Level.TimeSeconds + MapVoteRequestTimeout;
    bMapVoteRowsChanged = true;
    if (i == 0) {
        bNotifyCatalogChanged = true;
    }
}

private simulated final function ClientFinishMapVotePage(int requestId, bool bReceived)
{
    if (requestId != PendingRequestId) {
        return;
    }
    if (bReceived) {
        PendingRequestId = 0;
        bNotifyCatalogChanged = true;
        bRequestMapVotePage = true;
    } else {
        FailMapVotePage();
    }
}

defaultproperties
{
    MVF_PersonalBest=1
    MVF_Checkpoint=2
    MVF_DailyTrophy=4
    CatalogRevision=1
    ServerCatalogRevision=1
    ActiveModeIndex=-1
    ServerModeIndex=-1
    NetPriority=1.5
    NetUpdateFrequency=2
}
