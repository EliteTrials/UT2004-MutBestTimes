// A literal copy of UTComp_PRI with the intention to mirror its layout 1:1 up to the ColoredName property (which we need)
// Why not just use LRI.GetPropertyText("ColoredName")?
// -- Because the OldUnreal team broke it with patch 3374! The method will return the string unprocessed (without the correct color codes)
class UTComp_PRIMock extends LinkedReplicationInfo abstract hidedropdown;

// Must retain a 1:1 match with UTComp_PRI.uc
// <padding>
var int PickedUpFifty;
var int PickedUpHundred;
var int PickedUpAmp;
var int PickedUpVial;
var int PickedUpHealth;
var int PickedUpKeg;
var int PickedUpAdren;
var int NormalWepStatsAlt[15];
var int NormalWepStatsPrim[15];
var int NormalWepStatsAltHit[15];
var int NormalWepStatsPrimHit[15];
var int NormalWepStatsAltPercent[15];
var int NormalWepStatsPrimPercent[15];
var int NormalWepStatsAltDamage[15];
var int NormalWepStatsPrimDamage[15];
// </padding>
var string ColoredName;

struct ProxyPointer { };
struct ProxyObject extends ProxyPointer { var Object Object; };

final function static UTComp_PRIMock ToPRIMock(LinkedReplicationInfo object)
{
    local ProxyObject reference; local ProxyPointer pointer;
    local UTComp_PRIMock dereferenced;

    reference.Object = object;
    pointer = reference;

    return dereferenced;
}

static function string GetColoredName( PlayerReplicationInfo PRI )
{
    local LinkedReplicationInfo LRI;
    local string N;

    for( LRI = PRI.CustomReplicationInfo; LRI != None; LRI = LRI.NextReplicationInfo )
    {
        if( LRI.IsA('UTComp_PRI') )
        {
            // This worked before patch v3374
            // N = LRI.GetPropertyText( "ColoredName" );
            N = ToPRIMock(LRI).ColoredName;
            if( Len( N ) == 0 )
                return PRI.PlayerName;

            return N;
        }
    }
    return PRI.PlayerName;
}