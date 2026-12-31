//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
Class BTServer_RecordObject Extends Object;

// / Import or Export \ Record
var BTServer_RecordsData.sBTRecordInfo Record;
var int SavedMedalsVersion;
var int SavedDataVersion;

final function bool IsCompatible()
{
    return SavedDataVersion >= 0 && SavedDataVersion <= class'BTServer_RecordsData'.static.GetDataVersion()
        && SavedMedalsVersion <= class'BTServer_RecordsData'.static.GetMedalsVersion();
}

DefaultProperties
{
}
