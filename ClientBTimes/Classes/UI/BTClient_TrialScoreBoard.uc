// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_TrialScoreBoard extends ScoreBoard;

const ColumnTextInset = 4;

var() const string
    Header_Name,
    Header_Objectives,
    Header_Score,
    Header_Deaths,
    SubHeader_Time,
    Header_Ping,
    Header_PacketLoss,
    Header_Players,
    Header_Spectators,
    Header_ElapsedTime;

var protected const Texture BackgroundTexture;
var protected const color GrayColor;
var protected const color PrimaryColor, SecondaryColor;
var protected const Color SpectatorColor;

var() protected const float XClipOffset;
var() protected const float YClipOffset;

var protected BTClient_Config BTConfig; // Cached instance, see Init()
var protected const class<BTClient_Interaction> BTInterClass;

var protected transient string
    AdminSubText,
    ReadySubText,
    PremiumSubText;

var protected transient color TempColor;
var protected int SavedElapsedTime;
var protected float YOffset,
                NX, NXL,
                OX, OXL, OSize,
                DX, DXL,
                TX, TXL,
                PX, ETX, HX,
                OTHERX, OTHERXL;

var protected array<PlayerReplicationInfo> SortedPlayers, SortedSpectators;

private static function LinkedReplicationInfo GetGRI( PlayerReplicationInfo PRI )
{
    local LinkedReplicationInfo LRI;

    for( LRI = PRI.CustomReplicationInfo; LRI != None; LRI = LRI.NextReplicationInfo )
    {
        if( LRI.IsA('GroupPlayerLinkedReplicationInfo') )
        {
            return LRI;
        }
    }
    return none;
}

simulated function Init()
{
    super.Init();

    AdminSubText = #0xFF0000FF$"[Admin] "$SecondaryColor;
    ReadySubText = #0xFF8800FF$"[" $ class'ScoreBoardDeathMatch'.default.ReadyText $ "] "$SecondaryColor;
    PremiumSubText = #0x00FFFFFF$"[Premium] "$SecondaryColor;

    BTConfig = class'BTClient_Config'.static.FindSavedData();
}

simulated event DrawScoreboard(Canvas C)
{
	if(!UpdateGRI()) {
        return;
    }
    UpdateScoreBoard(C);
}

function bool UpdateGRI()
{
    local int i, j;

    if (!super.UpdateGRI()) {
        return false;
    }

    SortedPlayers.Length = 0;
    SortedSpectators.Length = 0;

    j = GRI.PRIArray.Length;
    // <Sort Players>

    // RED
    for( i = 0; i < j; ++ i )
    {
        if( GRI.PRIArray[i] == None || ((GRI.PRIArray[i].bOnlySpectator || GRI.PRIArray[i].bIsSpectator) && !GRI.PRIArray[i].bWaitingPlayer)
            || (GRI.PRIArray[i].Team == none || GRI.PRIArray[i].Team.TeamIndex != 0) )
            continue;

        SortedPlayers[SortedPlayers.Length] = GRI.PRIArray[i];
    }

    // BLUE
    for( i = 0; i < j; ++ i )
    {
        if( GRI.PRIArray[i] == None || ((GRI.PRIArray[i].bOnlySpectator || GRI.PRIArray[i].bIsSpectator) && !GRI.PRIArray[i].bWaitingPlayer)
            || (GRI.PRIArray[i].Team == none || GRI.PRIArray[i].Team.TeamIndex != 1) )
            continue;

        SortedPlayers[SortedPlayers.Length] = GRI.PRIArray[i];
    }

    // OTHER
    for( i = 0; i < j; ++ i )
    {
        if( GRI.PRIArray[i] == None || ((GRI.PRIArray[i].bOnlySpectator || GRI.PRIArray[i].bIsSpectator) && !GRI.PRIArray[i].bWaitingPlayer)
            || (GRI.PRIArray[i].Team != none && GRI.PRIArray[i].Team.TeamIndex <= 1) )
            continue;

        SortedPlayers[SortedPlayers.Length] = GRI.PRIArray[i];
    }
    // </Sort Players>

    // Sort Spectators
    for( i = 0; i < j; ++ i )
    {
        if( GRI.PRIArray[i] == None || ((!GRI.PRIArray[i].bOnlySpectator && !GRI.PRIArray[i].bIsSpectator) || GRI.PRIArray[i].bWaitingPlayer) )
            continue;

        // Hide spectator bots!
        if( GRI.PRIArray[i].bBot )
        {
            continue;
        }

        SortedSpectators[SortedSpectators.Length] = GRI.PRIArray[i];
    }
    return true;
}

simulated function UpdateScoreBoard(Canvas C)
{
    local int i, j;
    local string s;

    local float X, Y, XL, YL, TY;
    local float scale, inset, pingWidth;
    local Font oldFont;
    local float PredictedPY, PredictedSY;
    local float rowTileX, rowWidth, rowHeight, rowMargin;

    if( GRI == none )
        return; // Still receiving server state...

    scale = BTConfig.GetHUDScale(C.Viewport.Actor, BTConfig.ScoreboardHUDScale);
    oldFont = C.Font;
    inset = ColumnTextInset*scale;
    C.Font = BTInterClass.static.GetScreenFont(C, scale);
    C.TextSize( "T", XL, YL );
    rowMargin = 2*scale;
    rowHeight = YL*2 + 4*scale;

    if( SortedPlayers.Length != 0 )
    {
        PredictedPY = SortedPlayers.Length*(rowHeight + rowMargin);
    }
    PredictedPY += YL*3; // columns level 1&2

    if( SortedSpectators.Length != 0 )
    {
        PredictedSY = SortedSpectators.Length*(rowHeight + rowMargin);
        if( SortedPlayers.Length == 0 )
            PredictedSY += YL;
    }

    // Draw Scoreboard Table, Fill whole screen except X/Y ClipOffset pixels on each side
    X = C.ClipX-(XClipOffset*2);
    rowWidth = X - 2*inset;
    Y = Min( PredictedPY + PredictedSY + 2*inset, C.ClipY-(YClipOffset*2) + inset ); // 4 = spacing
    C.SetPos( XClipOffset, YClipOffset );
    C.DrawColor = BTConfig.CTable;
    C.DrawTile( BackgroundTexture, X, Y, 0, 0, 256, 256 );

    // Draw Level Title
    s = "Playing" @ Outer.Name;
    C.TextSize( s, XL, YL );
    C.SetPos( XClipOffset, FMax(0.0, YClipOffset - YL - 3*inset) );
    C.DrawColor = BTConfig.CTable;
    C.DrawTile( BackgroundTexture, XL + 4*inset, YL + 3*inset, 0, 0, 256, 256 );

    C.DrawColor = Class'BTClient_STY2SectionHeaderTop'.default.ImgColors[2]; // 2 = Selected
    BTInterClass.static.DrawColumnTile( C, XClipOffset + inset, FMax(inset, YClipOffset - YL - 2*inset), XL + 2*inset, YL + inset, 5 );
    BTInterClass.static.DrawHeaderText( C, XClipOffset + inset, FMax(inset, YClipOffset - YL - 2*inset), s, scale );

    // Draw Level Author
    s = "Map by" @ Level.Author;
    C.TextSize( s, XL, YL );
    C.SetPos( XClipOffset + X - XL - 4*inset, YClipOffset + Y );
    C.DrawColor = BTConfig.CTable;
    C.DrawTile( BackgroundTexture, XL + 4*inset, YL + 3*inset, 0, 0, 256, 256 );

    C.DrawColor = Class'BTClient_STY_ListSelection'.default.ImgColors[0];
    BTInterClass.static.DrawColumnTile( C, XClipOffset + X - XL - 3*inset, YClipOffset + Y + inset, XL + 2*inset, YL + inset, 5 );
    BTInterClass.static.DrawHeaderText( C, XClipOffset + X - XL - 3*inset, YClipOffset + Y + inset, s, scale );

    TY = YClipOffset + 2*inset;

    // Pre-Header

    // Calc Name
    HX = XClipOffset + inset;
    NX = HX;
    C.TextSize( "WWWWWWWWWWWWWWWWWWWW", NXL, YL );    // Name Width

    C.TextSize("000000000", OXL, YL);
    C.TextSize("0000000", DXL, YL);
    BTInterClass.static.RecordTimeTextSize(C, "00:00:00.000", TXL, YL,,, scale);
    if (Level.NetMode != NM_Standalone) {
        C.TextSize(class'ScoreBoardDeathMatch'.default.NetText, pingWidth, YL);
    }
    // Keep room for the numeric columns when the name column would push them offscreen.
    NXL = FMin(NXL, FMax(rowWidth*0.18, rowWidth - OXL - DXL - TXL - pingWidth - 10*inset));
    HX += 2*inset + NXL;
    OX = HX;

    // Calc Deaths
    HX += 2*inset + OXL;
    // C.TextSize( class'ScoreBoardDeathMatch'.default.DeathsText, XL, YL );
    DX = HX;

    // Calc Time
    HX += 2*inset + DXL;
    // C.TextSize( SubHeader_Time, XL, YL );
    TX = HX;

    // Calc Other
    HX += 60*scale + TXL;
    // C.TextSize( "Other", XL, YL );
    OTHERX = HX;
    C.TextSize( "WWWWWWWWWWWWWWWWWWWW", OTHERXL, YL );

    // Fits screen?
    if( X+XClipOffset <= OTHERX + OTHERXL )
    {
        OTHERX = 0;
    }

    // Draw Players Info Header
    C.SetPos( NX, TY );
    BTInterClass.static.DrawHeaderTile( C, NX, TY, NXL + inset, YL );
    BTInterClass.static.DrawHeaderText( C, NX, TY, Header_Name, scale );

    C.SetPos(NX + inset, TY + YL + 2*scale);
    C.DrawColor = SecondaryColor;
    C.DrawText( "Location" );

    C.SetPos( OX, TY );
    BTInterClass.static.DrawHeaderTile( C, OX, TY, OXL + inset, YL );
    BTInterClass.static.DrawHeaderText( C, OX, TY, class'ScoreBoardDeathMatch'.default.PointsText, scale );

    C.SetPos(OX + inset, TY + YL + 2*scale);
    C.DrawColor = SecondaryColor;
    C.DrawText( "Objectives" );

    C.SetPos( DX, TY );
    BTInterClass.static.DrawHeaderTile( C, DX, TY, DXL + inset, YL );
    BTInterClass.static.DrawHeaderText( C, DX, TY, class'ScoreBoardDeathMatch'.default.DeathsText, scale );

    C.SetPos( TX, TY );
    BTInterClass.static.DrawHeaderTile( C, TX, TY, TXL + inset, YL );
    BTInterClass.static.DrawHeaderText( C, TX, TY, Header_ElapsedTime, scale );

    C.SetPos(TX + inset, TY + YL + 2*scale);
    C.DrawColor = SecondaryColor;
    C.DrawText(class'BTStaticUtils'.static.FitMessageText(C, SubHeader_Time, TXL,, true));

    // if( OTHERX != 0 )
    // {
    //     C.SetPos( OTHERX, TY );
    //     BTInterClass.static.DrawHeaderTile( C, OTHERX, TY, OTHERXL + inset, YL );
    //     BTInterClass.static.DrawHeaderText( C, OTHERX, TY, "Other", scale );
    // }

    // Header done

    // Calc Ping
    if( Level.NetMode != NM_Standalone )
    {
        C.TextSize( class'ScoreBoardDeathMatch'.default.NetText, XL, YL );
        PX = ((XClipOffset+X)-XL);

        C.SetPos( PX - inset, TY );
        BTInterClass.static.DrawHeaderTile( C, PX - 2*inset, TY, XL + inset, YL );
        BTInterClass.static.DrawHeaderText( C, PX - 2*inset, TY, class'ScoreBoardDeathMatch'.default.NetText, scale );

        C.SetPos( PX - inset, TY + YL + 2*scale );
        C.DrawColor = SecondaryColor;
        C.DrawText( "P/L" );
    }

    // Get Height of this font
    C.TextSize( "A", XL, YL );
    // 4 = offset from table
    rowTileX = XClipOffset + inset;

    YOffset = TY - inset;

    // Draw Players
    j = SortedPlayers.Length;
    for( i = 0; i < j; ++ i )
    {
        if( SortedPlayers[i] == None )
            continue;

        if( YOffset+rowHeight + rowMargin >= C.ClipY-YClipOffset )
            break;

        YOffset += rowHeight + rowMargin;
        RenderPlayerRow( C, SortedPlayers[i], rowTileX, YOffset, rowWidth, rowHeight, scale );
    }

    YOffset += 2*inset;

    // Draw Spectators
    j = SortedSpectators.Length;
    for( i = 0; i < j; ++ i )
    {
        if( SortedSpectators[i] == None )
            continue;

        if( YOffset+rowHeight + rowMargin >= C.ClipY-YClipOffset )
            break;

        YOffset += rowHeight + rowMargin;
        RenderPlayerRow( C, SortedSpectators[i], rowTileX, YOffset, rowWidth, rowHeight, scale );
    }
    C.Font = oldFont;
}

protected function RenderPlayerRow(Canvas C, PlayerReplicationInfo player, float x, float y, float rowWidth, float rowHeight, float scale)
{
    local float rowTileX, rowTileY, rowTextY, xl, yl;
    local float rowSegmentHeight, inset;
    local float countryFlagWidth, countryFlagHeight, playerNameX, titleX, titleWidth, personalTitleWidth;
    local string s, countryCode, personalTitleText;
    local bool isSpectator;
    local int i;

    local BTClient_ClientReplication CRI;
    local LinkedReplicationInfo GLRI;
    local ReplicationInfo other;

    local Color textColor;

    TextColor = PrimaryColor;

    rowTileX = x;
    rowTileY = y;
    rowTextY = rowTileY + 2*scale;
    inset = ColumnTextInset*scale;
    rowSegmentHeight = rowHeight*0.5;
    isSpectator = player.bIsSpectator || player.bOnlySpectator;

    CRI = class'BTClient_ClientReplication'.static.GetCRI( player );
    // <BACKGROUND>
    if( player != Controller(Owner).PlayerReplicationInfo ) {
        C.DrawColor = Class'BTClient_STY_ListSelection'.default.ImgColors[0];
    } else {
        C.DrawColor = #0x4E4E3382;
        TextColor = #0xFFFF00FF;
    }

    if( player.bOutOfLives )
    {
        C.DrawColor.A = 20;
    }

    // C.DrawColor = C.DrawColor + (GetPlayerTeamColor( player )*0.05f);

    C.SetPos( rowTileX, rowTileY );
    C.DrawTile( BackgroundTexture, rowWidth, rowHeight, 0, 0, 256, 256 );
    // </BACKGROUND>

    // Draw Player Name
    playerNameX = NX + inset;
    if( CRI != none && CRI.CountryCode != "" )
    {
        if( CRI.CountryFlag == none )
        {
            CRI.CountryFlag = class'BTClient_CountryFlags'.static.LoadCountryFlag(CRI.CountryCode);
        }

        C.TextSize( "M", countryFlagWidth, countryFlagHeight );
        class'BTClient_CountryFlags'.static.GetCountryFlagSize(countryFlagHeight/scale, countryFlagWidth, countryFlagHeight);
        countryFlagWidth *= scale;
        countryFlagHeight *= scale;
        C.DrawColor = class'HUD'.default.WhiteColor;
        if( CRI.CountryFlag != none )
        {
            C.SetPos(NX + inset, rowTextY + rowSegmentHeight*0.5 - countryFlagHeight*0.5);
            C.DrawTile( CRI.CountryFlag, countryFlagWidth, countryFlagHeight, 0, 0, 128, 96 );
        }
        else
        {
            countryCode = Left( CRI.CountryCode, 3 );
            C.SetPos(NX + inset, rowTextY);
            C.DrawText( countryCode );
            C.TextSize( countryCode, countryFlagWidth, countryFlagHeight );
        }
        playerNameX += countryFlagWidth + 8*scale;
    }

    C.SetPos( playerNameX, rowTextY );
    C.DrawColor = TextColor;
    s = class'UTComp_PRIMock'.static.GetColoredName(player);
    C.DrawText(class'BTStaticUtils'.static.FitMessageText(C, s, OX - playerNameX - inset));

    // Draw Player Region
    C.SetPos(NX + inset, rowTextY + rowSegmentHeight);
    s = "";
    if( player.bAdmin )
    {
        s = AdminSubText;
    }
    if( player.bReadyToPlay && !isSpectator )
    {
        s $= ReadySubText;
    }
    if( CRI != none && CRI.bIsPremiumMember )
    {
        s $= PremiumSubText;
    }

    if( isSpectator )
    {
        s $= SpectatorColor$"";
    }
    else
    {
        s $= SecondaryColor$"";
    }
    if (CRI == none || CRI.Title == "") {
        s $= player.GetLocationName();
    }
    if (CRI != none && CRI.Title != "") {
        C.TextSize(s, xl, yl);
        titleX = playerNameX;
        titleWidth = OX - titleX - xl - 8*scale;
        if (titleWidth > 0) {
            personalTitleText = class'BTStaticUtils'.static.FitMessageText(C, CRI.Title, titleWidth);
            C.SetPos(titleX, rowTextY + rowSegmentHeight);
            C.DrawColor = CRI.PersonalTitleEffectColor;
            C.DrawText(personalTitleText);
            C.TextSize(personalTitleText, personalTitleWidth, yl);
            if (s != "") {
                C.SetPos(titleX + personalTitleWidth + inset, rowTextY + rowSegmentHeight);
                C.DrawColor = SecondaryColor;
                C.DrawText(s);
            }
        } else {
            C.SetPos(NX + inset, rowTextY + rowSegmentHeight);
            C.DrawColor = SecondaryColor;
            C.DrawText(s);
        }
    } else {
        C.SetPos(NX + inset, rowTextY + rowSegmentHeight);
        C.DrawText(s);
    }

    // Draw Score
    if( !isSpectator )
    {
        C.SetPos(OX + inset, rowTextY);
        C.DrawColor = TextColor;
        C.DrawText( string(Min( int(player.Score), 9999 )), true );

        if( ASPlayerReplicationInfo(player) != none && ASPlayerReplicationInfo(player).DisabledObjectivesCount+ASPlayerReplicationInfo(player).DisabledFinalObjective > 0 )
        {
            OSize = rowSegmentHeight*1.5f;

            // Draw Objectives
            C.SetPos(OX + inset, rowTextY - (OSize - rowSegmentHeight)*0.5f + rowSegmentHeight);
            C.DrawTile( Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final', OSize - inset, OSize - inset, 0.0, 0.0, 128, 128 );

            s = string(ASPlayerReplicationInfo(player).DisabledObjectivesCount+ASPlayerReplicationInfo(player).DisabledFinalObjective);
            C.TextSize( s, XL, YL );
            C.SetPos(OX + inset + OSize*0.5 - XL*0.5, rowTextY + rowSegmentHeight - scale);
            C.DrawColor = HUDClass.default.GoldColor;
            C.DrawText( s );
        }
    }

    if( !isSpectator )
    {
        // Draw Deaths
        C.SetPos(DX + inset, rowTextY);
        C.DrawColor = TextColor;
        C.DrawText( string(int(player.Deaths)) );
    }

    // Draw Time
    if( CRI != none && CRI.PersonalTime > 0 )
    {
        BTInterClass.static.DrawRecordTimeText(
            C,
            TX + inset,
            rowTextY+rowSegmentHeight,
            class'BTClient_Interaction'.static.FormatTime( CRI.PersonalTime ),
            class'BTStaticUtils'.default.PersonalBestColor,
            0.0,
            0.0,
            false,
            false,
            scale
        );
    }

    if( (GRI.ElapsedTime > 0 && GRI.Winner == none) || SavedElapsedTime == 0 )
        SavedElapsedTime = GRI.ElapsedTime;

    C.SetPos(TX + inset, rowTextY + 2*scale);
    C.DrawColor = TextColor;
    C.DrawText( class'BTClient_Interaction'.static.StrlNoMS( Max( 0, SavedElapsedTime-player.StartTime ) ) );

    if( OTHERX != 0 )
    {
        GLRI = GetGRI( player );
        if( GLRI != none )
        {
            i = int(GLRI.GetPropertyText("PlayerGroupId"));
            if( i != -1 )
            {
                foreach DynamicActors( class'ReplicationInfo', other )
                {
                    if( other.IsA('GroupInstance') && int(other.GetPropertyText("GroupId")) == i )
                    {
                        // Draw Other
                        C.SetPos( OTHERX, rowTextY );
                        SetPropertyText( string(Property'TempColor'.Name), other.GetPropertyText("GroupColor") );
                        C.DrawColor = TempColor;
                        C.DrawText( other.GetPropertyText("GroupName") );
                        break;
                    }
                }
            }
        }
    }

    if( Level.NetMode != NM_Standalone && !player.bBot )
    {
        s = string(Min( 999, 4*player.Ping ));
        C.TextSize( s, XL, YL );
        C.SetPos( rowTileX + rowWidth - XL - inset, rowTextY );
        C.DrawColor = TextColor;
        C.DrawText( s );

        if( player.PacketLoss > 0 )
        {
            s = string(player.PacketLoss);
            C.TextSize( s, XL, YL );
            C.SetPos( rowTileX + rowWidth - XL - inset, rowTextY+rowSegmentHeight );
            C.DrawColor = SecondaryColor;
            C.DrawText( s );
        }
    }
}

protected static function Color GetPlayerTeamColor(PlayerReplicationInfo player)
{
    local Color c;

    if( player.Team != none )
    {
        if( player.Team.TeamIndex == 0 )
            c = default.HUDClass.default.RedColor;
        else if( player.Team.TeamIndex == 1 )
            c = default.HUDClass.default.BlueColor;
        else c = default.HUDClass.default.GreenColor;
    }
    else if( player.bIsSpectator || player.bOnlySpectator )
    {
        c = default.HUDClass.default.GoldColor;
    }
    else
    {
        c = default.HUDClass.default.GreenColor;
    }
    return c;
}

#include classes/BTColorHashUtil.uci
#include classes/BTStringColorUtils.uci

defaultproperties
{
    XClipOffset=64
    YClipOffset=64

    Header_Spectators="Spectators"
    Header_Players="Players"

    Header_Name="NAME"
    Header_ElapsedTime="TIME"

    SubHeader_Time="Personal Best"

    HUDClass=class'HudBase'
    BTInterClass=class'BTClient_Interaction'
    BackgroundTexture=Texture'BTScoreBoardBG'

    GrayColor=(R=100,G=100,B=100,A=255)
    PrimaryColor=(R=255,G=255,B=255,A=255)
    SecondaryColor=(R=182,G=182,B=182,A=255)

    SpectatorColor=(R=255,G=255,B=0,A=255)
}
