// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTLevelCompletedMessage extends BTClient_LocalMessage;

const CHECKPOINT_RECAP = 3;

var Color RecordStateColor[3];
var Color CheckpointRecapColor;

/** Returns color A as a color tag. */
static final preoperator string $( Color A )
{
    return (Chr( 0x1B ) $ (Chr( Max( A.R, 1 )  ) $ Chr( Max( A.G, 1 ) ) $ Chr( Max( A.B, 1 ) )));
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

static function color GetColor(
    optional int RecordState,
    optional PlayerReplicationInfo MessageReceiver,
    optional PlayerReplicationInfo MessageInstigator
    )
{
    if (RecordState == CHECKPOINT_RECAP) {
        return default.CheckpointRecapColor;
    }
    return default.RecordStateColor[RecordState];
}

final static function string ExtractCheckpointRecap(out string message)
{
    local int separator;
    local string recap;

    separator = InStr(message, Chr(10));
    if (separator < 0) {
        return "";
    }

    recap = Mid(message, separator + 1);
    message = Left(message, separator);
    return recap;
}

// Make a copy of the temporary ClientMessage
static function string GetString( optional int RecordState,
    optional PlayerReplicationInfo MessageReceiver, optional PlayerReplicationInfo MessageInstigator,
    optional Object ReceiverClientReplication )
{
    local string s;

    s = super.GetString(RecordState, MessageReceiver, MessageInstigator, ReceiverClientReplication);
    if (RecordState == CHECKPOINT_RECAP) {
        return s;
    }

    s = Repl(s, "«", $static.GetColor(RecordState, MessageReceiver, MessageInstigator));
    if( MessageInstigator == MessageReceiver )
        return Repl( s, "%PLAYER%", "You have" );

    return
        Repl( s, "%PLAYER%",
            $class'HUD'.default.WhiteColor
            $ class'UTComp_PRIMock'.static.GetColoredName(MessageInstigator)
            $ $GetColor(RecordState, MessageReceiver, MessageInstigator)
        );
}

static function RenderComplexMessage(
    Canvas Canvas,
    out float XL,
    out float YL,
    optional String MessageString,
    optional int RecordState,
    optional PlayerReplicationInfo MessageReceiver,
    optional PlayerReplicationInfo MessageInstigator,
    optional Object ReceiverClientReplication
    )
{
    local byte  alpha;
    local float iconSize;

    alpha = Canvas.ForcedAlpha;
    Canvas.bForceAlpha = true;
    Canvas.ForcedAlpha = Canvas.DrawColor.A;
    Canvas.DrawTextClipped( MessageString, false );

    if (RecordState != CHECKPOINT_RECAP) {
        iconSize = YL*2.0;
        Canvas.SetPos(Canvas.CurX - iconSize - YL*0.33, Canvas.CurY + YL*0.5 - iconSize*0.5);
        Canvas.DrawColor = class'HUD'.default.WhiteColor;
        if (RecordState == 1) {
            Canvas.DrawTile(Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Single', iconSize, iconSize, 0, 0, 128, 128);
        } else if (RecordState == 0 || RecordState == 2) {
            Canvas.DrawTile(Texture'AS_FX_TX.Icons.ScoreBoard_Objective_Final', iconSize, iconSize, 0, 0, 128, 128);
        }
    }
    Canvas.ForcedAlpha = alpha;
    Canvas.bForceAlpha = false;
}

static simulated function ClientReceive(
    PlayerController P,
    optional int RecordState,
    optional PlayerReplicationInfo MessageReceiver,
    optional PlayerReplicationInfo MessageInstigator,
    optional Object ReceiverClientReplication
    )
{
    local BTClient_Config options;
    local BTClient_ClientReplication clientReplication;
    local Sound medalSound;
    local float soundVolume;
    local byte recordMedal;
    local int recordRank;
    local string completionText, checkpointRecap;

    clientReplication = BTClient_ClientReplication(ReceiverClientReplication);
    if (clientReplication != none) {
        completionText = clientReplication.ClientMessage;
        checkpointRecap = ExtractCheckpointRecap(completionText);
        clientReplication.ClientMessage = completionText;
    }
    super.ClientReceive( P, RecordState, MessageReceiver, MessageInstigator, ReceiverClientReplication );
    if (checkpointRecap != "") {
        clientReplication.ClientMessage = checkpointRecap;
        super.ClientReceive(P, CHECKPOINT_RECAP, MessageReceiver, MessageInstigator, ReceiverClientReplication);
        clientReplication.ClientMessage = completionText;
    }

    options = class'BTClient_Config'.static.FindSavedData();
    if (RecordState == 0 && options.bDisplayFail) {
        P.ClientPlaySound( options.FailSound, true, 2.0, SLOT_Talk );
    } else if (RecordState == 2 && options.bDisplayTied) {
        P.ClientPlaySound(options.TiedSound, true, 2.0, SLOT_Talk);
    } else if (RecordState == 1 && options.bDisplayNew) {
        if (clientReplication != none) {
            recordMedal = clientReplication.ClientMessageRecordMedal;
            recordRank = clientReplication.ClientMessageRecordRank;
            clientReplication.ClientMessageRecordMedal = 0;
            clientReplication.ClientMessageRecordRank = 0;
        }

        if (recordRank > 0) {
            if (recordMedal > 0 && recordMedal < 8) {
                medalSound = class'BTClient_Resources'.default.RecordMedalSounds[recordMedal];
                if (medalSound != none) {
                    soundVolume = 2.0 - (recordRank - 2) * 0.18;
                    if (soundVolume < 0.40) {
                        soundVolume = 0.40;
                    }
                    P.ClientPlaySound(medalSound, true, soundVolume, SLOT_Talk);
                }
            }
        } else {
            P.ClientPlaySound( options.NewSound, true, 2.0, SLOT_Talk );
        }
    }
}

// Taken from the canvas class. Changed to a different texture
final static function DrawHorizontal( Canvas C, float Y, float width )
{
    local float cx,cy;

    CX = C.CurX; CY = C.CurY;
    C.CurY = Y;
    C.DrawTile(Texture'ucgeneric.solidcolours.Black', width, 2, 0, 0, 2, 2);
    C.CurX = CX; C.CurY = CY;
}

// Taken from the canvas class. Changed to a different texture
final static function DrawVertical( Canvas C, float X, float height )
{
    local float cX,cY;

    CX = C.CurX; CY = C.CurY;
    C.CurX = X;
    C.DrawTile(Texture'ucgeneric.solidcolours.Black', 2, height, 0, 0, 2, 2);
    C.CurX = CX; C.CurY = CY;
}

defaultproperties
{
    Lifetime=6
    bComplexString=True

    DrawColor=(R=255,G=255,B=255,A=255)
    CheckpointRecapColor=(R=181,G=205,B=224,A=255)

    // Fail
    RecordStateColor(0)=(R=255,G=0,B=0,A=255)
    // Success
    RecordStateColor(1)=(R=255,G=255,B=0,A=255)
    // Tie
    RecordStateColor(2)=(R=60,G=60,B=60,A=255)
    FontSize=-1

    StackMode=SM_Down
    PosY=0.242
}
