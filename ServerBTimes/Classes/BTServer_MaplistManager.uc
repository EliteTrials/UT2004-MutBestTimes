class BTServer_MaplistManager extends MaplistManager
    dependson(BTServer_MaplistRecord);

var private transient bool bLoadingStoredRecords;

protected function InitializeMaplistRecords()
{
    bLoadingStoredRecords = true;
    super.InitializeMaplistRecords();
    bLoadingStoredRecords = false;
}

protected function MaplistRecord CreateRecord(string recordName)
{
    local MaplistRecord stockRecord;
    local BTServer_MaplistRecord indexedRecord;
    local string objectName;

    if (recordName == "") {
        return None;
    }

    objectName = Repl(recordName, " ", Chr(27));
    stockRecord = new(None, objectName) class'MaplistRecord';
    if (bLoadingStoredRecords && !ValidGameType(stockRecord.GetGameType())) {
        return stockRecord;
    }

    indexedRecord = new(None, objectName $ "_BT") class'BTServer_MaplistRecord';
    indexedRecord.InitializeFromStockRecord(stockRecord, recordName);
    return indexedRecord;
}

protected function int RemoveRecord(int gameIndex, int recordIndex)
{
    local BTServer_MaplistRecord indexedRecord;
    local MaplistRecord stockRecord;

    indexedRecord = BTServer_MaplistRecord(Groups[gameIndex].Records[recordIndex]);
    stockRecord = new(None,
        Repl(indexedRecord.GetSourceRecordName(), " ", Chr(27))) class'MaplistRecord';
    stockRecord.ClearConfig();

    return super.RemoveRecord(gameIndex, recordIndex);
}
