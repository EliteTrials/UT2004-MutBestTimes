//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe and Marco Hulden. All Rights Reserved.
//=============================================================================
class BTStore extends Object within MutBestTimes
    config(BTStore);

enum ETarget
{
    T_Pawn,
    T_Vehicle,
    T_Player,
    T_Manual
};

struct sItem
{
    var() string Name;
    var() string ID;
    var() string Type;
    var() string ItemClass;
    /** Optional GUI-only render class and overlay for items implemented by gameplay scripts. */
    var() string PreviewClass, PreviewOverlay;
    var() int Cost;
    var() string Desc;
    var() string IMG;

    /** Deprecated! Use "Access=Admin" instead */
    var() bool bAdminGiven;
    var() bool bPassive;

    var() string Conditions;
    var() array<string> Vars;

    /** Additional dropchance added on top of the default dropchance. */
    var() private float DropChance;

    var() enum EAccess
    {
        /** Default. Standard buying. */
        Buy,

        /** Has zero cost. */
        Free,

        /** Requires admin activation or anything below this. */
        Admin,

        /** The item is for premium players only. */
        Premium,

        /** The item is exclusive. */
        Private,

        /** The item is no longer in use and remains just for archiving purposes */
        Vaulted,

        /** The item can only be found as a drop. */
        Drop,
    } Access;

    var() enum ERarity
    {
        Basic,
        Fine,
        Uncommon,
        Rare,
        Exotic,
        Ascended,
        Legendary,
    } Rarity;

    var() ETarget ApplyOn;

    var transient Material CachedIMG;
    var transient string CachedCategory;
    var transient class<Actor> CachedClass;
};

var() array<sItem> Items;
var() globalconfig array<sItem> CustomItems;
var() const float DefaultDropChance;

struct sCategory
{
    /** Name of the category. */
    var string Name;

    /** All types that belong in the category. */
    var array<string> Types;
};

var() globalconfig array<sCategory> Categories;

/** A list of selectable teams, maximum is 3. */
var() globalconfig array<struct sTeam{
    /** Name of the team. */
    var string Name;

    /** Earned points by the team. */
    var float Points;

    /** Amount of earned votes for the team. */
    var int Voters;

    /** The id of an item, which is the item needed(and activate) to be part of the team. */
    var string ItemID;
    var string BannerItemID;
}> Teams;

/** When this goal is reached by a team, all points and voters will be reset, the winning team's supporters will receive benefits. */
var() globalconfig int TeamPointsGoal;
var() globalconfig bool bEnabled;

final function Free()
{
    // Free items that potentionally hold references to other objects.
    Items.Length = 0;
}

final function int FindPlayerTeam( BTClient_ClientReplication CRI )
{
    local int i;

    for( i = 0; i < Teams.Length; ++ i )
    {
        if( PDat.IsUsingItemById( CRI.PlayerIndex, Teams[i].ItemID ) )
        {
            return i;
        }
    }
    return -1;
}

final function bool AddPointsForTeam( MutBestTimes BT, BTClient_ClientReplication CRI, int teamIndex, float points )
{
    Teams[teamIndex].Points += points;
    MRI.Teams[teamIndex].Points = Teams[teamIndex].Points;
    SaveConfig();

    PDat.Player[CRI.PlayerIndex].TeamPointsContribution += points;
    if( Teams[teamIndex].Points >= TeamPointsGoal )
    {
        TeamWon( BT, teamIndex );
    }
    return true;
}

final function TeamWon( MutBestTimes BT, int teamIndex )
{
    local int i;
    local Controller C;
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    for( i = 0; i < PDat.Player.Length; ++ i )
    {
        // Reward this player?
        if( !PDat.HasItem( i, Teams[teamIndex].ItemID ) )
        {
            continue;
        }

        PDat.SilentRemoveItem( BT, i, Teams[teamIndex].ItemID );
        PDat.Player[i].bPendingTeamReward = PDat.Player[i].TeamPointsContribution > 0;
    }
    SaveAll();

    for( i = 0; i < Teams.Length; ++ i )
    {
        Teams[i].Voters = 0;
        Teams[i].Points = 0.00;

        MRI.Teams[i].Voters = 0;
        MRI.Teams[i].Points = 0.0;
    }
    SaveConfig();

    Level.Game.Broadcast( Outer, Teams[teamIndex].Name @ "has won!, all players have pending rewards!");

    // Reward all players currently ingame. The rest will be rewarded upon connecting.
    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        PC = PlayerController(C);
        if( PC == none )
            continue;

        CRI = GetRep( PC );
        if( CRI == none )
            continue;

        if( !PDat.Player[CRI.PlayerIndex].bPendingTeamReward )
            continue;

        CRI.EventTeamIndex = -1;
        RewardTeamPlayer( BT, CRI );
        PDat.Player[CRI.PlayerIndex].bPendingTeamReward = false;
        PDat.Player[CRI.PlayerIndex].TeamPointsContribution = 0.0;
    }
}

final function RewardTeamPlayer( MutBestTimes BT, BTClient_ClientReplication CRI )
{
    local int playerIndex;
    local float rewardScaling;

    playerIndex = CRI.PlayerIndex;
    rewardScaling = PDat.Player[playerIndex].TeamPointsContribution / 10F;
    PDat.GiveCurrencyPoints( BT, playerIndex, 100.0*rewardScaling, true );
    PDat.AddExperience( BT, playerIndex, 200.0*rewardScaling );
    BTServer_TrialMode(CurMode).PerformItemDrop( PlayerController(CRI.Owner), FMin( 15.00*rewardScaling, 99.00 ) );
}

final function bool AddVoteForTeam( int teamIndex )
{
    ++ Teams[teamIndex].Voters;
    MRI.Teams[teamIndex].Voters = Teams[teamIndex].Voters;
    SaveConfig();
    return true;
}

final function bool IsTeamItem( string itemID, optional out int teamIndex )
{
    local int i;

    for( i = 0; i < Teams.Length; ++ i )
    {
        if( Teams[i].ItemID ~= itemID )
        {
            teamIndex = i;
            return true;
        }
    }
    teamIndex = -1;
    return false;
}

// Checks if player has a team item ignoring the active status.
final function bool HasATeamItem( BTClient_ClientReplication CRI )
{
    local int i;

    for( i = 0; i < Teams.Length; ++ i )
    {
        if( PDat.HasItem( CRI.PlayerIndex, Teams[i].ItemID ) )
        {
            return true;
        }
    }
    return false;
}

final function bool Evaluate( MutBestTimes BT, int itemSlot )
{
    local array<string> conditions;
    local string prop, val;
    local int i, colon, not;
    local bool breverse;

    if( Items[itemSlot].Conditions == "" )
    {
        return true;
    }

    Split( Items[itemSlot].Conditions, "?", conditions );
    if( conditions.Length == 0 )
    {
        conditions[conditions.Length] = Items[itemSlot].Conditions;
    }

    for( i = 0; i < conditions.Length; ++ i )
    {
        colon = InStr( conditions[i], ":" );
        if( colon == -1 )
        {
            not = InStr( conditions[i], "!" );
            if( not == -1 )
            {
                continue;
            }

            colon = not;
        }

        breverse = not != -1;

        prop = Left( conditions[i], colon );
        val = Mid( conditions[i], colon );
        switch( prop )
        {
            case "game":
                if( (breverse && BT.Level.Game.GameName ~= val) || (!breverse && !(BT.Level.Game.GameName ~= val)) )
                {
                    return false;
                }
                break;

            case "map":
                if( (breverse && BT.CurrentMapName ~= val) || (!breverse && !(BT.CurrentMapName ~= val)) )
                {
                    return false;
                }
                break;
        }
    }
    return true;
}

// Load in PreBeginPlay.
final static function BTStore Load( MutBestTimes newOuter )
{
    local BTStore this;
    local int i, j;

    if( !default.bEnabled )
    {
        return none;
    }

    StaticSaveConfig();
    this = new(newOuter) default.Class;

    if( this.CustomItems.Length > 0 )
    {
        j = this.Items.Length;
        this.Items.Insert( j, this.CustomItems.Length );
        for( i = 0; i < this.CustomItems.Length; ++ i )
        {
            this.Items[j + i] = this.CustomItems[i];
            if (this.Items[j + i].IMG != "")
            {
                this.Items[j + i].CachedIMG = Material(DynamicLoadObject( this.Items[j + i].IMG, class'Material', true ));
            }
        }
    }
    this.Cache();
    return this;
}

final function Cache()
{
    local int i, j, missingItemClassCount;
    local string outCategoryName, missingItemClassExamples;

    for( i = 0; i < Items.Length; ++ i )
    {
        if (Items[i].IMG != "")
        {
            Items[i].CachedIMG = Material(DynamicLoadObject( Items[i].IMG, class'Material', true ));
        }

        Items[i].CachedClass = none;
        if (Items[i].ItemClass != "") {
            Items[i].CachedClass = class<Actor>(DynamicLoadObject(Items[i].ItemClass, class'Class', true));
            if (Items[i].CachedClass == none) {
                ++missingItemClassCount;
                if (missingItemClassCount <= 5) {
                    missingItemClassExamples $= " " $ Items[i].ID $ "=" $ Items[i].ItemClass;
                }
            }
        }
        // Cache the cateogry in which each item resists.
        // (This operation is quite expensive, takes about 100ms per request(300+ items).
        for( j = 0; j < Categories.Length; ++ j )
        {
            outCategoryName = Categories[j].Name;
            if( ItemIsInCategory( Items[i].Type, outCategoryName ) )
            {
                Items[i].CachedCategory $= "&"$Categories[j].Name;
            }
        }

        if( Items[i].bAdminGiven && Items[i].Access != Vaulted )
        {
            Items[i].Access = Admin;
        }

        if( Items[i].DropChance == 0.0 )
        {
            Items[i].DropChance = 1.0;
        }
    }
    if (missingItemClassCount > 0) {
        Warn("Failed to load" @ missingItemClassCount @ "store item classes; examples:" $ missingItemClassExamples);
    }
    AddToPackageMap( "TextureBTimes" );
}

final function int FindCategory( string categoryName )
{
    local int i;

    for( i = 0; i < Categories.Length; ++ i )
    {
        if( Categories[i].Name ~= categoryName )
        {
            return i;
        }
    }
    return -1;
}

final function Material GetCategoryIcon(string categoryName)
{
    local int i;
    local string matchedCategory;

    for (i = 0; i < Items.Length; ++i) {
        if (Items[i].CachedIMG == none || Items[i].Access == Vaulted) {
            continue;
        }

        if (categoryName ~= "Admin") {
            if (Items[i].Access < Admin || Items[i].Access == Premium) {
                continue;
            }
        } else if (categoryName ~= "Premium") {
            if (Items[i].Access != Premium) {
                continue;
            }
        } else {
            matchedCategory = categoryName;
            if (!ItemIsInCategory(Items[i].Type, matchedCategory)) {
                continue;
            }
        }

        return Items[i].CachedIMG;
    }

    return none;
}

final function bool ItemIsInCategory( string itemType, out string categoryName )
{
    local int categoryIndex, i;
    local int asterik;

    categoryIndex = FindCategory( categoryName );
    if( categoryIndex == -1 )
        return false;

    if( categoryName == "" || (categoryName ~= "All" || categoryName ~= "Admin") )
    {
        return true;
    }
    else if( ((itemType == "" || !HasCategory( itemType )) && categoryName ~= "Other") )
    {
        categoryName = "Other";
        return true;
    }

    for( i = 0; i < Categories[categoryIndex].Types.Length; ++ i )
    {
        asterik = InStr( Categories[categoryIndex].Types[i], "*" );
        if(
            Categories[categoryIndex].Types[i] ~= itemType
            ||
            (
                asterik != -1
                &&
                Left( Categories[categoryIndex].Types[i], asterik ) ~= Left( itemType, asterik )
            )
        )
        {
            return true;
        }
    }
    return false;
}

final function bool HasCategory( string itemType )
{
    local int i, j;
    local int asterik;

    for( i = 0; i < Categories.Length; ++ i )
    {
        for( j = 0; j < Categories[i].Types.Length; ++ j )
        {
            asterik = InStr( Categories[i].Types[j], "*" );
            if( Categories[i].Types[j] ~= itemType ||
                (asterik != -1 && Left( Categories[i].Types[j], asterik ) ~= Left( itemType, asterik )) )
                return true;
        }
    }
}

final function int FindItemByID( string id )
{
    local int i;

    for( i = 0; i < Items.Length; ++ i )
    {
        if( Items[i].ID ~= id )
        {
            return i;
        }
    }
    return -1;
}

final function float GetItemDropChance( int itemIndex )
{
    local float bonus;

    if( Items[itemIndex].Access == Drop )
    {
        bonus += 0.05;
    }
    return DefaultDropChance*(1.0 + bonus)*Items[itemIndex].DropChance;
}

final function int GetRandomItem()
{
    local int randomIndex, tries;

tryagain:
    randomIndex = Rand(Items.Length);
    if( Items[randomIndex].Access != Drop )
    {
        if( tries >= Items.Length )
        {
            return -1;
        }
        ++ tries;
        goto tryagain;
    }
    return randomIndex;
}

final function float GetResalePrice( int itemIndex )
{
    return Items[itemIndex].Cost*0.25;
}

final function GetPlayerItemMetadata(
    int itemIndex,
    out BTClient_ClientReplication.sPlayerItemClient item)
{
    local int i;
    local string key, value;

    item.Name = Items[itemIndex].Name;
    item.ItemClass = Items[itemIndex].ItemClass;
    if (Items[itemIndex].PreviewClass != "") {
        item.ItemClass = Items[itemIndex].PreviewClass;
    }
    item.ItemType = Items[itemIndex].Type;
    item.Desc = Items[itemIndex].Desc;
    item.Access = Items[itemIndex].Access;
    item.Rarity = Items[itemIndex].Rarity;
    item.IconTexture = Items[itemIndex].CachedIMG;
    item.PreviewOverlay = Items[itemIndex].PreviewOverlay;
    if (item.PreviewOverlay == "") {
        for (i = 0; i < Items[itemIndex].Vars.Length; ++i) {
            if (Divide(Items[itemIndex].Vars[i], ":", key, value) && key ~= "OverlayMat") {
                item.PreviewOverlay = value;
            }
        }
    }
}

/** Called when an item is activated/deactivated either through the store or via a programmatic function. */
final function ItemToggled( int playerIndex, string itemID, bool status )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;
    local int outTeamIndex;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC != none )
    {
        switch( itemID )
        {
            case "perk_press_assistance":
                CRI.bAutoPress = status;
                break;

        default:
            if( IsTeamItem( itemID, outTeamIndex ) )
            {
                if( status )
                {
                    CRI.EventTeamIndex = outTeamIndex;
                }
                else
                {
                    CRI.EventTeamIndex = -1;
                }

                // Give existing supporters their banner reward!
                if( status && PDat.HasItem( playerIndex, Teams[outTeamIndex].ItemID ) && !PDat.HasItem( playerIndex, Teams[outTeamIndex].BannerItemID ) )
                {
                    PDatManager.GiveItem( CRI, Teams[outTeamIndex].BannerItemID );
                }
            }
            break;
        }
    }
    // Handle toggling of items for non-living players.
}

/** Called when an item is removed from a player either through selling or removal by an admin. */
final function ItemRemoved( int playerIndex, string itemID )
{
    switch( itemID )
    {
        case "perk_press_assistance":
            // Stimulate as if the item got toggled off.
            ItemToggled( playerIndex, itemID, false ); // FIXME: Dangerous code.
            break;
    }
}

/** Called when an item was bought by a player or through the "GiveItem" function. */
final function OnItemAcquired( BTClient_ClientReplication CRI, string itemID )
{
    local int outTeamIndex;

    if( IsTeamItem( itemID, outTeamIndex ) )
    {
        AddVoteForTeam( outTeamIndex );
        PDatManager.GiveItem( CRI, Teams[outTeamIndex].BannerItemID );
    }
}

/**
 * Called when an item becomes active either through possesing a Pawn, entering a Vehicle, or joing the game as a PlayerController.
 * @other Actor the item is supposed to get applied to.
 */
final function ItemActivated( Actor other, BTClient_ClientReplication CRI, string itemID )
{
    local LinkedReplicationInfo customRep;
    local int outTeamIndex;

    switch( itemID )
    {
        case "MNAFAccess":
            for( customRep = Controller(other).PlayerReplicationInfo.CustomReplicationInfo; customRep != none; customRep = customRep.NextReplicationInfo )
            {
                if( customRep.IsA('MNAFLinkedRep') )
                {
                    customRep.SetPropertyText( "bIsUnique", "1" );
                    break;
                }
            }
            break;

        case "perk_press_assistance":
            CRI.bAutoPress = true;
            break;

        default:
            if( IsTeamItem( itemID, outTeamIndex ) )
            {
                CRI.EventTeamIndex = outTeamIndex;
                Level.Game.Broadcast( Outer, Controller(other).GetHumanReadableName() @ "is supporting" @ Store.Teams[outTeamIndex].Name );
            }
            break;
    }
}

final function ModifyPawn( Pawn other, BTServer_PlayersData data, BTClient_ClientReplication CRI )
{
    ApplyOwnedItems( other, data, CRI, ETarget.T_Pawn );
}

final function ModifyVehicle( Pawn other, Vehicle v, BTServer_PlayersData data, BTClient_ClientReplication CRI )
{
    ApplyOwnedItems( v, data, CRI, ETarget.T_Vehicle );
}

final function ModifyPlayer( PlayerController other, BTServer_PlayersData data, BTClient_ClientReplication CRI )
{
    ApplyOwnedItems( other, data, CRI, ETarget.T_Player );
}

private final function ApplyOwnedItems( Actor other, BTServer_PlayersData data, BTClient_ClientReplication CRI, ETarget target )
{
    local int i, j, itemSlot, curType;
    local bool bIsKnown;
    local array<string> addedTypes;
    local int playerIndex;

    // data.BT.FullLog( "ApplyOwnedItems(" @ other @ CRI @ target @ ")" );
    playerIndex = CRI.PlayerIndex;
    if( playerIndex == -1 ) // Replication not yet ready!
        return;

    j = data.Player[playerIndex].Inventory.BoughtItems.Length;
    for( i = 0; i < j; ++ i )
    {
        if( !data.Player[playerIndex].Inventory.BoughtItems[i].bEnabled )
        {
            continue;
        }

        itemSlot = FindItemByID( data.Player[playerIndex].Inventory.BoughtItems[i].ID );
        if( itemSlot == -1 || Items[itemSlot].Access == Vaulted || Items[itemSlot].ApplyOn != target )
        {
            continue;
        }

        if( Items[itemSlot].Type != "" )
        {
            for( curType = 0; curType < addedTypes.Length; ++ curType )
            {
                if( addedTypes[curType] ~= Items[itemSlot].Type )
                {
                    bIsKnown = true;
                    break;
                }
            }

            if( bIsKnown )
            {
                bIsKnown = false;
                continue;
            }
            addedTypes[addedTypes.Length] = Items[itemSlot].Type;
        }

        if( ActivateItem( other, itemSlot ) )
        {
            ItemActivated( other, CRI, Items[itemSlot].ID );
        }
    }
}

public final function bool ActivateItem( Actor other, int index )
{
    local class<Actor> itemClass;
    local Actor itemObject;

    if (Items[index].Access == Vaulted) {
        return false;
    }

    // Items with no defined class should always return true e.g. Experience booster items.
    if( Items[index].ItemClass == "" )
    {
        return true;
    }

    itemClass = Items[index].CachedClass;
    if( itemClass == none )
    {
        return false;
    }

    // Apply the vars on the pawn's instance if the item's class equals the target(@other)
    if( other.Class == itemClass || ClassIsChildOf( other.Class, itemClass ) )
    {
        itemObject = other;
    }
    else
    {
        itemObject = other.Spawn( itemClass, other,, other.Location, other.Rotation );
        // Failed to spawn or it destroyed itself in BeginPlay.
        if( itemObject == none )
        {
            return false;
        }
    }
    ApplyVariablesOn( itemObject, Items[index].Vars );
    return true;
}

private final function ApplyVariablesOn( Actor other, array<string> variables )
{
    local array<string> s;
    local int i;

    for( i = 0; i < variables.Length; ++ i )
    {
        Split( variables[i], ":", s );
        switch( Locs(s[0]) )
        {
            case "overlaymat":
                other.SetOverlayMaterial( Material(DynamicLoadObject( s[1], class'Material', true )), 9999.00, true );
                break;

            default:
                other.SetPropertyText( s[0], s[1] );
                break;
        }
    }
}

final function bool CanBuyItem( PlayerController buyer, BTClient_ClientReplication CRI, int index, out string msg )
{
    local int playerIndex;

    if (Items[index].Access == Vaulted) {
        msg = Items[index].Name @ "has been vaulted and can no longer be bought.";
        return false;
    }

    playerIndex = CRI.PlayerIndex;
    if( PDat.HasItem( playerIndex, Items[index].Id ) )
    {
        msg = "You do already own" @ Items[index].Name;
        return false;
    }

    if( IsTeamItem( Items[index].Id ) && HasATeamItem( CRI ) )
    {
        msg = "You have already voten for a team!";
        return false;
    }

    if( buyer.PlayerReplicationInfo.bAdmin || buyer.Level.NetMode == NM_Standalone )
        return true;

    switch( Items[index].Access )
    {
        case Buy:
            if( !PDat.HasCurrencyPoints( playerIndex, Items[index].Cost ) )
            {
                msg = "You do not have enough Liandri Credits to buy" @ Items[index].Name;
                return false;
            }
            break;

        case Free:
            break;

        case Admin:
            msg = "Sorry" @ Items[index].Name @ "can only be given by admins!";
            return false;
            break;

        case Premium:
            if( !PDat.Player[playerIndex].bHasPremium )
            {
                msg = "Sorry" @ Items[index].Name @ "is only for admins and premium players!";
                return false;
            }
            break;

        case Private:
            msg = "Sorry" @ Items[index].Name @ "is an exclusive item!";
            return false;
            break;

        case Drop:
            msg = "Sorry" @ Items[index].Name @ "is drop only item!";
            return false;
            break;
    }
    return true;
}

defaultproperties
{
    bEnabled=true
    DefaultDropChance=0.05

    // Teams(0)=(Name="Team Netliot",ItemId="team_netliot",BannerItemID="team_netliot_banner")
    // Teams(1)=(Name="Team BigBad",ItemId="team_bigbad",BannerItemID="team_bigbad_banner")
    TeamPointsGoal=1000

    /** All items. */
    Categories(0)=(Name="All")

    /** Any item with no type. */
    Categories(1)=(Name="Other")

    /** Any adminonly item. */
    Categories(2)=(Name="Admin")
    Categories(3)=(Name="Premium")

    /** Any item type of Trailer. */
    Categories(4)=(Name="Trailers",Types=("Trailer","FeetTrailer"))

    /** Any item that is an upgrade e.g. EXP boost etc. */
    Categories(5)=(Name="Upgrades",Types=("UP_*"))

    /** Any item that effects gameplay either practically or visually. */
    Categories(6)=(Name="Perks",Types=("Perk_*"))

    // Upgrades
    Items(0)=(Name="Trailer",ID="Trailer",Access=Premium,Rarity=Ascended,Type="FeetTrailer",Desc="Customizable(Colors,Texture) trailer")
    Items(1)=(Name="MNAF Plus",ID="MNAFAccess",Type="UP_MNAF",Access=Premium,Rarity=Exotic,Desc="Gives you access to MNAF member options",ApplyOn=T_Player)

    // Upgrades - Bonuses
    Items(2)=(Name="+100% EXP Bonus",ID="exp_bonus_1",Type="UP_EXPBonus",Rarity=Uncommon,Cost=1000,Desc="Get +100% EXP bonus for the next 4 play hours!",bPassive=true,IMG="TextureBTimes.StoreIcons.EXPBOOST_IMAGE",DropChance=0.3,ApplyOn=T_Player)
    Items(3)=(Name="+200% EXP Bonus",ID="exp_bonus_2",Type="UP_EXPBonus",Rarity=Uncommon,Cost=3000,Desc="Get +200% EXP bonus for the next 24 play hours!",bPassive=true,IMG="TextureBTimes.StoreIcons.EXPBOOST_IMAGE2",ApplyOn=T_Player)
    Items(4)=(Name="Liandri Credit Booster",ID="cur_bonus_1",Type="UP_CURBonus",Rarity=Uncommon,Access=Premium,Desc="Double your Liandri Credit earnings for the next 24 play hours!",bPassive=true,IMG="TextureBTimes.StoreIcons.CURBOOST_IMAGE",ApplyOn=T_Player)
    Items(5)=(Name="+5% Dropchance Bonus",ID="drop_bonus_1",Type="UP_DROPBonus",Rarity=Rare,Access=Drop,Desc="Get +5% Dropchance bonus for the next 24 play hours!",bPassive=true,Dropchance=1.0,Cost=50,ApplyOn=T_Player)

    // Player Skins
    Items(6)=(Name="Grade F Skin",Id="skin_grade_f",Type="Skin",Rarity=Fine,ItemClass="Engine.Pawn",Cost=2000,Access=Drop,Desc="Official Wire Skin F",IMG="TextureBTimes.GradeF_FB",Vars=("OverlayMat:TextureBTimes.GradeF_FB"))
    Items(7)=(Name="Grade E Skin",Id="skin_grade_e",Type="Skin",Rarity=Fine,ItemClass="Engine.Pawn",Cost=2000,Access=Drop,Desc="Official Wire Skin E",IMG="TextureBTimes.GradeE_FB",Vars=("OverlayMat:TextureBTimes.GradeE_FB"))
    Items(8)=(Name="Grade D Skin",Id="skin_grade_d",Type="Skin",Rarity=Fine,ItemClass="Engine.Pawn",Cost=2000,Access=Drop,Desc="Official Wire Skin D",IMG="TextureBTimes.GradeD",Vars=("OverlayMat:TextureBTimes.GradeD"))

    // Player Perks
    Items(9)=(Name="Dodge Assistance",ID="perk_dodge_assistance",Type="Perk_Dodge",Access=Vaulted,Desc="Assists the player with timing dodges",IMG="TextureBTimes.PerkIcons.matrix",ApplyOn=T_Player)
    Items(10)=(Name="Press Assistance",ID="perk_press_assistance",Type="Perk_Press",Access=Free,Desc="Auto presses for the player upon touch of any objective",IMG="TextureBTimes.PerkIcons.trollface",ApplyOn=T_Player)

    // Vehicle Skins
    Items(11)=(Name="Golden Vehicle",Id="vskin_gold",Type="VehicleSkin",Rarity=Rare,ItemClass="Engine.Vehicle",Access=Premium,Desc="Drive around with a golden vehicle!",IMG="XGameShaders.PlayerShaders.PlayerShieldSh",Vars=("OverlayMat:XGameShaders.PlayerShaders.PlayerShieldSh"),ApplyOn=T_Vehicle)

    // Map medals
    Items(12)=(Name="Captain Leg",ID="mod_rfoot",Type="Mod",Access=Drop,Rarity=Exotic,ItemClass="ClientBTimes@CLIENT_PACKAGE_VERSION@.BTItem_ChoppedLeg",Desc="Chop your right leg!")
    // Items(13)=(Name="Mutant",ID="mod_mutant",Type="Mod",Access=Drop,Rarity=Exotic,ItemClass="BTItem_Mutant",Desc="Reveal your true self!")

    // test items
    // Items(13)=(Name="Geometric Absolution",ID="md_gemab",Type="Medal",ItemClass="ClientBTimes@CLIENT_PACKAGE_VERSION@.BTItem_TestMedal",Rarity=Rare,Access=Private,Desc="A medal to showcase your completion of Geometric Absolute",IMG="AS_FX_TX.Icons.ScoreBoard_Objective_Final",ApplyOn=T_Manual)
    // Items(14)=(Name="Vote for team Netliot",Id="team_netliot",Type="Team",Cost=100,bPassive=true,Desc="Buy this item to support team Netliot",IMG="BT_PremiumSkins.BT_TeamBanners.TeamNetnetBanner",ApplyOn=T_Player)
    // Items(15)=(Name="Vote for team BigBad",Id="team_bigbad",Type="Team",Cost=100,bPassive=true,Desc="Buy this item to support team BigBad",IMG="BT_PremiumSkins.BT_TeamBanners.TeamBigBadShader",ApplyOn=T_Player)
}
