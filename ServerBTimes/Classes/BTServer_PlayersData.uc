//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_PlayersData extends Object
    dependson(BTStructs)
    hidedropdown;

#exec obj load file="ClientBTimes@CLIENT_PACKAGE_VERSION@.u"

// Data structure changelog:
//      Version 1 30/11/2026: Added SavedDataVersion
//      Version 2 03/12/2026: Converted packed dates to Unix timestamps.
//      Version 3: Renamed the Dev medal achievement to Architect.
const VERSION = 3;
const VERSION_UNIX_TIMESTAMPS = 2;
const SIGNATURE = "EliotVU"; // Change the signature if you bump the version unofficially.

struct sBTPlayerInfo
{
    var string
        PLID,                                                                   // GUID
        PLNAME,                                                                 // NAME
        PLCHAR;                                                                 // CHARACTER

    var int
        PLObjectives,                                                           // OBJECTIVES
        PLHijacks,                                                              // BROKEN RECORDS
        PLSF,                                                                   // SOLO FINISH
        PLAP,
        PLAchiev;                                                               // Achievement points

    /** Zero-based all-time rank at the last saved visit. */
    var int LastKnownRank;

    /** Last known ranking score since leaving. */
    var float LastKnownPoints;

    var deprecated array<string>
        RecentLostRecords,
        RecentSetRecords; // Legacy input for the one-time import.

    var deprecated int RegisterDate, LastPlayedDate; // Deprecated packed dates, read only during migration.
    // Unix timestamp
    var int RegisteredAt, LastPlayedAt;
    var string LastIpAddress;
    var string IpCountry;

    /** Amount of times this player has played a map inc revotes. */
    var int Played;

    /** How many hours this player has played. */
    var float PlayHours;

    /** Last login or processed time of the current level's TimeSeconds */
    var transient float _LastLoginTime;
    var transient bool bIsActive;

    var transient float PLPoints[3];
    var transient int PLPersonalRecords[3];
    var transient int PLTopRecords[3];
    var transient int PLRankedRecords[3];

    // bitmasked indexes to all maps that the player has a record on, including its personal time index which is shifted to the right.
    var transient array<int> Records;
    // One-based handles into BTRanks, ordered by record points.
    var transient array<int> RankedRecords;

    // a.k.a AchievementStatus
    struct sAchievementProgress
    {
        /** ID of this achievement that this player is working on. */
        var name ID;

        /** Progress of <type> this player has reached so far! */
        var int Progress;   // -1 indicates the achievement is earned if it is not a progressable achievement.
    };

    /** All achievements that this player is working on */
    var array<sAchievementProgress> Achievements;

    struct sLevel
    {
        /** The total "experience" this player earned playing on this server. */
        var int Experience;

        /** The amount of not-spent points this player has. */
        var int BTPoints; // *Currency
    };

    var sLevel LevelData;

    struct sInventory
    {
        var() BTClient_TrailerInfo.sRankData TrailerSettings;

        struct sBoughtItem
        {
            var string ID;
            var bool bEnabled;
            var string RawData;
            /** Number of copies this player owns. */
            var byte Count;
        };

        var array<sBoughtItem> BoughtItems;
    };

    var sInventory Inventory;

    struct sTrophy
    {
        var string ID;
    };

    var array<sTrophy> Trophies;

    /** Various booleans for this player. */
    var int PlayerFlags;

    var bool bHasPremium;
    var string Title;

    /** Amount of points this player has scored for his voted team. */
    var float TeamPointsContribution;

    /** Whether this player had voted, contributed and that team won. When joining a reward will be given based on this. */
    var bool bPendingTeamReward;
    var int TrophiesExchanged, PersonalBestsSet;
    // Zero means no snapshot. Otherwise, these store the count plus one.
    var int LastBriefingPersonalBests, LastBriefingMedals;
};

var array<sBTPlayerInfo> Player;
var private transient array<int> CompletedAchievementCounts;
var int SavedDataVersion;
// Cleared when ranking inputs change and renewed when this data is saved.
var string RankingsDataStamp;
// Optional sidecar. Older packages start empty and receive a roster on pull.
// Rebuild the transient index by GUID so local player order is irrelevant.
struct GroupVisit
{
    var string Guid;
    var int Stamp;
};
var array<GroupVisit> GroupActivity;
var transient array<int> GroupDates, GroupPlayerIds;
var string GroupActivityRevision;
var int GroupInactivityDays, GroupActivityPlayers;
var string SavedSignature;

var int TotalCurrencySpent;
var int TotalItemsBought;

struct sMedalTargetPins
{
    var int PlayerId;
    var array<int> MapIds; // One-based indices into the records data.
};
// Sorted by player ID and contains only players with saved pins.
var array<sMedalTargetPins> PinnedMedalTargets;

var transient int TotalActivePlayersCount;
var transient bool bCachedData;

final function IndexGroupActivity()
{
    local int head[256];
    local array<int> links;
    local int i, bucket, entry;

    GroupDates.Length = 0;
    GroupDates.Length = Player.Length;
    links.Length = GroupActivity.Length;
    for (i = 0; i < GroupActivity.Length; ++i) {
        bucket = class'HttpUtil'.static.HexToDec(Left(GroupActivity[i].Guid, 2)) & 255;
        links[i] = head[bucket];
        head[bucket] = i + 1;
    }
    for (i = 0; i < Player.Length; ++i) {
        bucket = class'HttpUtil'.static.HexToDec(Left(Player[i].PLID, 2)) & 255;
        for (entry = head[bucket] - 1; entry >= 0; entry = links[entry] - 1) {
            if (Player[i].PLID ~= GroupActivity[entry].Guid) {
                GroupDates[i] = GroupActivity[entry].Stamp;
                break;
            }
        }
    }
}

static final function bool GroupOrder(BTServer_PlayersData players, int first, int second)
{
    local string a, b;

    if (first < players.GroupPlayerIds.Length && second < players.GroupPlayerIds.Length
        && players.GroupPlayerIds[first] != players.GroupPlayerIds[second]) {
        return players.GroupPlayerIds[first] < players.GroupPlayerIds[second];
    }
    a = Caps(players.Player[first].PLID);
    b = Caps(players.Player[second].PLID);
    if (a == b) {
        return first < second;
    }
    return a < b;
}

final function bool IsCompatible()
{
    return (SavedSignature == "" || SavedSignature == SIGNATURE)
        && SavedDataVersion >= 0 && SavedDataVersion <= VERSION;
}

final function bool Init( MutBestTimes mut )
{
    if (SavedSignature == "") {
        SavedSignature = SIGNATURE;
    }

    return ConvertData();
}

final function bool ConvertData()
{
    local int i, oldSlot, newSlot;

    if (SavedDataVersion >= VERSION) {
        return false;
    }

    if (SIGNATURE != SavedSignature) {
        Warn("Data incompatible, Data signature mismatch.");
        return false;
    }

    if (SavedDataVersion < VERSION_UNIX_TIMESTAMPS) {
        for (i = 0; i < Player.Length; ++i) {
            Player[i].RegisteredAt = class'BTUnixTime'.static.ImportPackedDate(Player[i].RegisterDate);
            Player[i].LastPlayedAt = class'BTUnixTime'.static.ImportPackedDate(Player[i].LastPlayedDate);
            Player[i].RegisterDate = 0;
            Player[i].LastPlayedDate = 0;
        }
    }

    if (SavedDataVersion < 3) {
        for (i = 0; i < Player.Length; ++i) {
            oldSlot = FindAchievementStatusByID(i, 'medal_dev');
            if (oldSlot == -1) continue;
            newSlot = FindAchievementStatusByID(i, 'medal_architect');
            if (newSlot == -1) {
                Player[i].Achievements[oldSlot].ID = 'medal_architect';
            } else {
                if (Player[i].Achievements[oldSlot].Progress == -1) {
                    Player[i].Achievements[newSlot].Progress = -1;
                }
                Player[i].Achievements.Remove(oldSlot, 1);
            }
        }
    }

    RankingsDataStamp = "";
    SavedDataVersion = VERSION;
    return true;
}

final function InvalidateCache()
{
    local int i;

    for( i = 0; i < Player.Length; ++ i )
    {
        Player[i].bIsActive = false;
        Player[i].PLPoints[0] = 0;
        Player[i].PLPoints[1] = 0;
        Player[i].PLPoints[2] = 0;
        Player[i].PLPersonalRecords[0] = 0;
        Player[i].PLPersonalRecords[1] = 0;
        Player[i].PLPersonalRecords[2] = 0;
        Player[i].PLTopRecords[0] = 0;
        Player[i].PLTopRecords[1] = 0;
        Player[i].PLTopRecords[2] = 0;
        Player[i].PLRankedRecords[0] = 0;
        Player[i].PLRankedRecords[1] = 0;
        Player[i].PLRankedRecords[2] = 0;
        Player[i].Records.Length = 0;
        Player[i].RankedRecords.Length = 0;
    }
}

final function bool HasTrophy( int playerIndex, string trophyID )
{
    local int i, j;

    if( playerIndex == -1 )
        return false;

    j = Player[playerIndex].Trophies.Length;
    for( i = 0; i < j; ++ i )
    {
        if( Player[playerIndex].Trophies[i].ID ~= trophyID )
        {
            return true;
        }
    }
    return false;
}

final function AddTrophy( int playerIndex, string trophyID )
{
    local int j;

    if( playerIndex == -1 )
        return;

    j = Player[playerIndex].Trophies.Length;
    Player[playerIndex].Trophies.Length = j + 1;
    Player[playerIndex].Trophies[j].ID = trophyID;
}

final function bool IsUsingItemById( int playerIndex, string itemId )
{
    local int i, j;

    if( playerIndex == -1 )
        return false;

    j = Player[playerIndex].Inventory.BoughtItems.Length;
    for( i = 0; i < j; ++ i )
    {
        if( Player[playerIndex].Inventory.BoughtItems[i].ID ~= itemId )
        {
            return Player[playerIndex].Inventory.BoughtItems[i].bEnabled;
        }
    }
    return false;
}

final function bool HasItem( int playerIndex, string itemId, optional out int itemSlot )
{
    local int i, j;

    if( playerIndex == -1 )
        return false;

    itemSlot = -1;
    j = Player[playerIndex].Inventory.BoughtItems.Length;
    for( i = 0; i < j; ++ i )
    {
        if( Player[playerIndex].Inventory.BoughtItems[i].ID ~= itemId )
        {
            itemSlot = i;
            return true;
        }
    }
    return false;
}

final function bool HasEquippedItemOfType( MutBestTimes BT, int playerIndex, string itemType, optional out int outItemIndex )
{
    local int i, j;
    local int itemIndex;

    if( playerIndex == -1 )
        return false;

    outItemIndex = -1;
    j = Player[playerIndex].Inventory.BoughtItems.Length;
    for( i = 0; i < j; ++ i )
    {
        if (!Player[playerIndex].Inventory.BoughtItems[i].bEnabled) {
            continue;
        }

        itemIndex = BT.Store.FindItemById(Player[playerIndex].Inventory.BoughtItems[i].ID);
        if (itemIndex == -1 || BT.Store.Items[itemIndex].Access == Vaulted) {
            continue;
        }

        if (BT.Store.Items[itemIndex].Type ~= itemType)
        {
            outItemIndex = itemIndex;
            return true;
        }
    }
    return false;
}

final function SilentRemoveItem( MutBestTimes BT, int playerIndex, string itemId )
{
    local int i;

    if( playerIndex == -1 )
        return;

    if( HasItem( playerIndex, itemId, i ) )
    {
        BT.Store.ItemRemoved( playerIndex, itemId );
        Player[playerIndex].Inventory.BoughtItems.Remove( i, 1 );
    }
}

final function RemoveItem( MutBestTimes BT, BTClient_ClientReplication CRI, string itemId )
{
    local int i, playerIndex;

    playerIndex = CRI.PlayerIndex;
    if( playerIndex == -1 )
        return;

    if( HasItem( playerIndex, itemId, i ) )
    {
        BT.Store.ItemRemoved( playerIndex, itemId );
        Player[playerIndex].Inventory.BoughtItems.Remove( i, 1 );
        CRI.ClientNotifyItemRemoved( itemId );
    }
}

final function GetItemState( int playerIndex, string itemId, out byte bBought, out byte bEnabled )
{
    local int i;

    if( HasItem( playerIndex, itemId, i ) )
    {
        bBought = 1;
        bEnabled = byte(Player[playerIndex].Inventory.BoughtItems[i].bEnabled);
    }
}

final function bool HasCurrencyPoints( int playerIndex, int amount )
{
    return Player[playerIndex].LevelData.BTPoints >= amount;
}

final function SpendCurrencyPoints( MutBestTimes BT, int playerIndex, int amount )
{
    if( amount == 0 )
        return;

    Player[playerIndex].LevelData.BTPoints = Max( Player[playerIndex].LevelData.BTPoints - amount, 0 );
    BT.NotifySpentCurrency( playerIndex, amount );

    TotalCurrencySpent += amount;
}

final function GiveCurrencyPoints( MutBestTimes BT, int playerIndex, int amount, optional bool shouldIgnoreBonuses )
{
    if( amount == 0 )
        return;

    if( amount > 0 && !shouldIgnoreBonuses && HasItem( playerIndex, "cur_bonus_1" ) )
    {
        amount *= 2;
    }
    Player[playerIndex].LevelData.BTPoints += amount;
    BT.NotifyGiveCurrency( playerIndex, amount );
}

final function GiveAchievementPoints( MutBestTimes BT, int playerIndex, int amount )
{
    Player[playerIndex].PLAchiev += amount;
    BT.NotifyAchievementPointsEarned( playerIndex, amount );
}

/** Make sure the playerSlot's are incremented by 1 when calling. */
final function AddExperienceList( MutBestTimes BT, array<BTStructs.sPlayerReference> playerRefs, int experience )
{
    local int i;

    for( i = 0; i < playerRefs.Length; ++ i )
    {
        if( playerRefs[i].PlayerIndex >= 0 )
        {
            AddExperience( BT, playerRefs[i].PlayerIndex, experience );
        }
    }
}

final function AddExperience( MutBestTimes BT, int playerIndex, int experience )
{
    local int preLevel, postLevel;
    local int expPoints;

    if( experience <= 0 )
        return;

    preLevel = GetLevel( playerIndex );
    if( preLevel >= BT.MaxLevel )
        return;

    expPoints = experience;
    if( BT.CurMode != none )
    {
        expPoints += BT.CurMode.ExperienceBonus;
    }

    if( HasItem( playerIndex, "exp_bonus_1" ) )
    {
        expPoints *= 2;
    }
    else if( HasItem( playerIndex, "exp_bonus_2" ) )
    {
        expPoints *= 3;
    }
    Player[playerIndex].LevelData.Experience += expPoints;
    BT.NotifyExperienceAdded( playerIndex, expPoints );
    postLevel = GetLevel( playerIndex );
    if( postLevel > preLevel )
    {
        Player[playerIndex].LevelData.BTPoints += (BT.PointsPerLevel * (postLevel - preLevel)) * postLevel;

        BT.NotifyLevelUp( playerIndex, postLevel );
    }
}

final function RemoveExperience( MutBestTimes BT, int playerIndex, int experience )
{
    local int preLevel, postLevel;

    if( Player[playerIndex].LevelData.Experience <= 0 || experience <= 0 )
        return;

    preLevel = GetLevel( playerIndex );
    Player[playerIndex].LevelData.Experience = Max( Player[playerIndex].LevelData.Experience - experience, 0 );
    BT.NotifyExperienceRemoved( playerIndex, experience );
    postLevel = GetLevel( playerIndex );
    if( postLevel < preLevel )
    {
        Player[playerIndex].LevelData.BTPoints = Max( Player[playerIndex].LevelData.BTPoints - (BT.PointsPerLevel * (preLevel - postLevel)), 0 );

        BT.NotifyLevelDown( playerIndex, postLevel );
    }
}

final function int GetLevel( int playerIndex, optional out float levelPercent )
{
    local float experienceTest, lastExperienceTest;
    local int levelNum;

    while( true )
    {
        lastExperienceTest = experienceTest;

        experienceTest += (100f * ((1.0f + 0.01f * (levelNum-1)) * levelNum));
        if( Player[playerIndex].LevelData.Experience < experienceTest )
        {
            break;
        }
        ++ levelNum;
    }

    levelPercent = (float(Player[playerIndex].LevelData.Experience) - lastExperienceTest) / (experienceTest - lastExperienceTest);
    return levelNum;
}

final function int FindAchievementStatusByIDSTRING( int playerIndex, string id )
{
    local int i;

    if( playerIndex == -1 )
        return -1;

    for( i = 0; i < Player[playerIndex].Achievements.Length; ++ i )
    {
        if( string(Player[playerIndex].Achievements[i].ID) ~= id )
        {
            return i;
        }
    }
    return -1;
}

final function int FindAchievementStatusByID( int playerIndex, name id )
{
    local int i;

    if( playerIndex == -1 )
        return -1;

    for( i = 0; i < Player[playerIndex].Achievements.Length; ++ i )
    {
        if( Player[playerIndex].Achievements[i].ID == id )
        {
            return i;
        }
    }
    return -1;
}

final function int CreateAchievementStatus( int playerIndex, name achievementId )
{
    if( playerIndex == -1 )
        return -1;

    // Make sure that this is actually an achieveable achievement!
    Player[playerIndex].Achievements.Insert( 0, 1 );
    Player[playerIndex].Achievements[0].ID = achievementId;
    return 0;
}

final function DeleteAchievementsStatus( int playerIndex )
{
    if( playerIndex == -1 )
        return;

    Player[playerIndex].Achievements.Length = 0;
    InvalidateCompletedAchievementCount(playerIndex);
}

final function bool HasCompletedAchievement( MutBestTimes BT, int playerIndex, int achievementIndex )
{
    local name achievementId;
    local int achievementStatusIdx;

    achievementId = BT.AchievementsManager.Achievements[achievementIndex].ID;
    achievementStatusIdx = FindAchievementStatusByID( playerIndex, achievementId );
    if( achievementStatusIdx == -1 )
    {
        return false;
    }

    return Player[playerIndex].Achievements[achievementStatusIdx].Progress == -1
                || Player[playerIndex].Achievements[achievementStatusIdx].Progress >= BT.AchievementsManager.Achievements[achievementIndex].Count;
}

final function int CountCompletedAchievements( MutBestTimes BT, int playerIndex )
{
    local int i, numAchievements;

    EnsureCompletedAchievementCountCache();
    if (CompletedAchievementCounts[playerIndex] >= 0) {
        return CompletedAchievementCounts[playerIndex];
    }

    for( i = 0; i < Player[playerIndex].Achievements.Length; ++ i )
    {
        if( Player[playerIndex].Achievements[i].Progress == -1
            || Player[playerIndex].Achievements[i].Progress >= BT.AchievementsManager.GetCountForAchievement( Player[playerIndex].Achievements[i].ID ) )
        {
            ++ numAchievements;
        }
    }
    CompletedAchievementCounts[playerIndex] = numAchievements;
    return numAchievements;
}

final function InvalidateCompletedAchievementCount(int playerIndex)
{
    EnsureCompletedAchievementCountCache();
    CompletedAchievementCounts[playerIndex] = -1;
}

final function IncrementCompletedAchievementCount(int playerIndex)
{
    EnsureCompletedAchievementCountCache();
    if (CompletedAchievementCounts[playerIndex] >= 0) {
        ++CompletedAchievementCounts[playerIndex];
    }
}

final function TrackNewAchievementStatus(int playerIndex, int requirement)
{
    EnsureCompletedAchievementCountCache();
    if (requirement == 0 && CompletedAchievementCounts[playerIndex] >= 0) {
        ++CompletedAchievementCounts[playerIndex];
    }
}

private function EnsureCompletedAchievementCountCache()
{
    local int i, previousLength;

    if (CompletedAchievementCounts.Length >= Player.Length) {
        return;
    }

    previousLength = CompletedAchievementCounts.Length;
    CompletedAchievementCounts.Length = Player.Length;
    for (i = previousLength; i < CompletedAchievementCounts.Length; ++i) {
        CompletedAchievementCounts[i] = -1;
    }
}

// Returns the PlayerIndex for the player with given guid, -1 if none.
final function int FindPlayerByID( string playerGuid )
{
    local int i;

    for( i = 0; i < Player.Length; ++ i )
    {
        if( Player[i].PLID == playerGuid )
        {
            return i;
        }
    }
    return -1;
}

//==============================================================================
// Creates a player account on basis of a GUID.
// Note to access the real index always cut the return value by -1
// 0 and -1 are used as NONE
final function int CreatePlayer(string playerGuid, int loginDate)
{
    local int j;

    j = Player.Length;
    Player.Length = j+1;
    Player[j].PLID = playerGuid;
    Player[j].RegisteredAt = loginDate;
    RankingsDataStamp = "";
    return j+1;
}

final function AppendCachedRecord(int playerIndex, int mapIndex, int recordIndex)
{
    local int i;

    if (playerIndex >= 0 && playerIndex < Player.Length) {
        i = Player[playerIndex].Records.Length;
        Player[playerIndex].Records[i] = (mapIndex << 16) | (recordIndex & 0x0000FFFF);
    }
}

final function RemoveCachedRecord(int playerIndex, int mapIndex)
{
    local int i;

    for (i = 0; i < Player[playerIndex].Records.Length; ++i) {
        if ((Player[playerIndex].Records[i] >>> 16) == mapIndex) {
            Player[playerIndex].Records.Remove(i, 1);
            return;
        }
    }
}

private function int FindMedalPinOwnerSlot(int playerId)
{
    local int first, last, middle;

    last = PinnedMedalTargets.Length;
    while (first < last) {
        middle = (first + last)/2;
        if (PinnedMedalTargets[middle].PlayerId < playerId) {
            first = middle + 1;
        } else {
            last = middle;
        }
    }
    return first;
}

private function int FindMedalPinSlot(int ownerSlot, int mapId)
{
    local int i;

    for (i = 0; i < PinnedMedalTargets[ownerSlot].MapIds.Length; ++i) {
        if (PinnedMedalTargets[ownerSlot].MapIds[i] == mapId) {
            return i;
        }
    }
    return -1;
}

final function bool IsMedalTargetPinned(int playerId, int mapId)
{
    local int ownerSlot;

    ownerSlot = FindMedalPinOwnerSlot(playerId);
    return ownerSlot < PinnedMedalTargets.Length && PinnedMedalTargets[ownerSlot].PlayerId == playerId
        && FindMedalPinSlot(ownerSlot, mapId) >= 0;
}

final function bool ToggleMedalTargetPin(int playerId, int mapId)
{
    local int ownerSlot, pinSlot;

    if (playerId <= 0 || playerId > Player.Length || mapId <= 0) {
        return false;
    }

    ownerSlot = FindMedalPinOwnerSlot(playerId);
    if (ownerSlot == PinnedMedalTargets.Length || PinnedMedalTargets[ownerSlot].PlayerId != playerId) {
        PinnedMedalTargets.Insert(ownerSlot, 1);
        PinnedMedalTargets[ownerSlot].PlayerId = playerId;
    } else {
        pinSlot = FindMedalPinSlot(ownerSlot, mapId);
        if (pinSlot >= 0) {
            PinnedMedalTargets[ownerSlot].MapIds.Remove(pinSlot, 1);
            if (PinnedMedalTargets[ownerSlot].MapIds.Length == 0) {
                PinnedMedalTargets.Remove(ownerSlot, 1);
            }
            return true;
        }
    }

    pinSlot = PinnedMedalTargets[ownerSlot].MapIds.Length;
    if (pinSlot >= 32) {
        return false;
    }
    PinnedMedalTargets[ownerSlot].MapIds[pinSlot] = mapId;
    return true;
}

final function bool RemoveMedalTargetMapId(int mapId)
{
    local int ownerSlot, pinSlot, pinnedMapId;
    local bool bChanged;

    for (ownerSlot = PinnedMedalTargets.Length - 1; ownerSlot >= 0; --ownerSlot) {
        for (pinSlot = PinnedMedalTargets[ownerSlot].MapIds.Length - 1; pinSlot >= 0; --pinSlot) {
            pinnedMapId = PinnedMedalTargets[ownerSlot].MapIds[pinSlot];
            if (pinnedMapId == mapId) {
                PinnedMedalTargets[ownerSlot].MapIds.Remove(pinSlot, 1);
                bChanged = true;
            } else if (pinnedMapId > mapId) {
                PinnedMedalTargets[ownerSlot].MapIds[pinSlot] = pinnedMapId - 1;
                bChanged = true;
            }
        }

        if (PinnedMedalTargets[ownerSlot].MapIds.Length == 0) {
            PinnedMedalTargets.Remove(ownerSlot, 1);
        }
    }
    return bChanged;
}

defaultproperties
{
}
