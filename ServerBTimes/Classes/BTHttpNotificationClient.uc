// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTHttpNotificationClient extends Info
    config(MutBestTimes);

const TrialMode = "TM";
const TrialMapName = "TMN";
const TrialMapTime = "TMT";
const TrialPlayerName = "TPN";
const TrialPlayerGUID = "TPG";
const WebBTimesUpdate = "Update";

const RSetCode = 1;
const RDelCode = 2;
const RMovCode = 3;

var() globalconfig string Host;
var() globalconfig string SecurityHash;
var() globalconfig bool bStripNameColors;

var private MutBestTimes BT;
var private HttpSock Socket;
var protected array<string> Params;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    super.PostBeginPlay();
    BT = MutBestTimes(Owner);
}

event Destroyed()
{
    Disconnect();
    super.Destroyed();
}

/** Strips all color tags from A. */
static final preoperator string %( string A )
{
    local int i;

    while( true )
    {
        i = InStr( A, Chr( 0x1B ) );
        if( i != -1 )
        {
            A = Left( A, i ) $ Mid( A, i + 4 );
            continue;
        }
        break;
    }
    return A;
}

final function AddParam( coerce string Option, coerce string Value )
{
    local int i;

    i = Params.Length;
    Params.Length = i + 1;
    Params[i] = Option $ "=" $ Value;
}

function Send()
{
    local string URL;
    local int i;

    if (BT.bDeleteMe) {
        Params.Length = 0;
        return;
    }
    if (Socket == none) {
        Params.Length = 0;
        return;
    }
    if (Socket.bDeleteMe) {
        Socket = none;
        Params.Length = 0;
        return;
    }
    if (Socket.Level == none) {
        Socket = none;
        Params.Length = 0;
        return;
    }
    if (Socket.Level.bLevelChange) {
        Socket = none;
        Params.Length = 0;
        return;
    }

    URL = Host;
    if( InStr( URL, "?" ) == -1 )
        URL $= "?";

    AddParam( "SH", SecurityHash );
    for( i = 0; i < Params.Length; ++ i )
    {
        URL $= Params[i];
        if( i != Params.Length - 1 )
            URL $= "&";
    }

    Socket.Get( URL );
    Params.Length = 0;

    BT.FullLog("HTTP:Sent");
}

/** Notify the remote server to download the latest WebBTimes.html. */
function NotifyUpdate()
{
    AddParam( WebBTimesUpdate, "1" );
    Send();
}

/** Notify that a record was set/updated. */
function NotifyRecordSet( int mapIndex, int playerId, float newTime )
{
    SetCode( RSetCode );
    AddParam(TrialMode, BT.CurMode.ModePrefix);                      // STR, GTR, RTR
    AddParam(TrialMapName, BT.RDat.Rec[mapIndex].TMN);
    AddParam( TrialMapTime, newTime );                              // in float i.e. 61323.74
    //class'HttpUtil'.static.ReplaceChar( BT.PDat.Player[playerId-1].PLNAME, "&", "&amp;");
    AddParam(TrialPlayerName, Eval(bStripNameColors, %BT.PDat.Player[playerId-1].PLNAME, BT.PDat.Player[playerId-1].PLNAME));
    AddParam(TrialPlayerGUID, BT.PDat.Player[playerId-1].PLID);
    Send();
}

/** Notify that a record was completely deleted. Note:The record slot is actually re-created with empty data if it was deleted while the map was active. */
function NotifyRecordDeleted( int mapIndex )
{
    SetCode( RDelCode );
    AddParam(TrialMapName, BT.RDat.Rec[mapIndex].TMN);
    Send();
}

/** Notify that a solo(not to be confused with all the records in a solo map!) record has been deleted. */
function NotifySoloRecordDeleted( int mapIndex, int recordIndex )
{
    SetCode( RDelCode );
    AddParam(TrialMapName, BT.RDat.Rec[mapIndex].TMN);
    AddParam(TrialPlayerGUID, BT.PDat.Player[BT.RDat.Rec[mapIndex].PSRL[recordIndex].PLs-1].PLID);
    Send();
}

/** Notify that the cached mapname was renamed by an admin. */
function NotifyRecordMoved( string oldName, string newName )
{
    SetCode( RMovCode );
    AddParam( "OldName", oldName );
    AddParam( "NewName", newName );
    Send();
}

final function SetCode( byte code )
{
    AddParam( "Code", code );
}

final function Connect()
{
    if (Socket != none) {
        if (!Socket.bDeleteMe && Socket.Level != none) {
            if (Socket.Level == Level && !Socket.Level.bLevelChange) {
                return;
            }
        }
    }

    if (BT.bDeleteMe) {
        return;
    }

    if (Level.bLevelChange) {
        return;
    }

    Socket = none;
    Socket = Spawn(class'HttpSock', self);
    if (Socket != none && !BT.bDeleteMe) {
        BT.FullLog("HTTP:Connected");
    }
}

final function Disconnect()
{
    local HttpSock socketToDestroy;

    socketToDestroy = Socket;
    Socket = none;
    if (socketToDestroy == none) {
        return;
    }
    if (socketToDestroy.bDeleteMe) {
        return;
    }
    if (socketToDestroy.Level.bLevelChange) {
        return;
    }

    socketToDestroy.Destroy();
    BT.FullLog("HTTP:Disconnected");
}

defaultproperties
{
    RemoteRole=ROLE_None
}
