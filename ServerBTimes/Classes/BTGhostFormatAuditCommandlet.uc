//=============================================================================
// Development-only commandlet for auditing legacy ghost packages.
//=============================================================================
class BTGhostFormatAuditCommandlet extends Commandlet
    dependson(BTGhostData);

const TargetDataVersion = 6;
const DefaultDecodePassCount = 100;
const MaxLegacyObjectsPerPackage = 16;

event int Main(string Parms)
{
    local array<BTGhostData> ghostData;
    local array<string> packageNames, objectNames;
    local array<int> dataVersions, moveCounts, legacyPayloadBytes;
    local string mode, packageList, packageName, objectName, remainingPackages, nextPackages, passText;
    local int i, j, pass, passes, decodePassCount, decodeMoveCount, loadedCount, legacyCount, moveCount;
    local int objectIndex, firstObjectIndex;
    local int velocityCount, accelerationCount, rotationCount, newPayloadBytes;
    local int totalLegacyMoves, totalAllMoves, totalConvertedMoves, upgradedCount;
    local float legacyChecksum, v6Checksum, payloadRatio;
    local bool bHasMode, bHasPassCount, bHasMore, bConvert;
    local BTGhostData ghost;
    local BTGhostData.sGhostFrameDataType frame;

    bHasMode = Divide(Parms, "|", mode, remainingPackages);
    if (bHasMode) {
        bHasPassCount = Divide(remainingPackages, "|", passText, packageList);
        if (bHasPassCount) {
            passes = int(passText);
        } else {
            packageList = remainingPackages;
        }
    } else {
        mode = "audit";
        packageList = Parms;
    }

    mode = Locs(mode);
    if (passes <= 0) {
        passes = DefaultDecodePassCount;
    }
    decodePassCount = passes;
    if (mode == "audit") {
        decodePassCount = 1;
    }
    if (packageList == "") {
        Log("Usage: ucc BTGhostFormatAudit [audit|load|legacy|convert|v6]|[passes]|PackageA;PackageB;...");
        return 1;
    }

    remainingPackages = packageList;
    do {
        bHasMore = Divide(remainingPackages, ";", packageName, nextPackages);
        if (!bHasMore) {
            packageName = remainingPackages;
        } else {
            remainingPackages = nextPackages;
        }

        if (packageName != "") {
            packageNames[packageNames.Length] = packageName;
        }
    } until (!bHasMore);

    Log("AUDIT|BEGIN|Mode=" $ mode $ "|Packages=" $ string(packageNames.Length) $ "|Passes=" $ string(passes));
    for (i = 0; i < packageNames.Length; ++i) {
        ghost = BTGhostData(DynamicLoadObject(packageNames[i] $ ".BTGhost", class'BTGhostData', true));
        if (ghost == none) {
            firstObjectIndex = loadedCount;
            for (objectIndex = 0; objectIndex < MaxLegacyObjectsPerPackage; ++objectIndex) {
                objectName = packageNames[i];
                if (objectIndex > 0) {
                    objectName $= "(" $ string(objectIndex) $ ")";
                }
                ghost = BTGhostData(DynamicLoadObject(packageNames[i] $ "." $ objectName, class'BTGhostData', true));
                if (ghost == none) {
                    continue;
                }

                objectNames[loadedCount] = objectName;
                ghostData[loadedCount] = ghost;
                dataVersions[loadedCount] = ghost.DataVersion;
                moveCounts[loadedCount] = ghost.GetMoveCount();
                legacyPayloadBytes[loadedCount] = moveCounts[loadedCount] * 42;
                totalAllMoves += moveCounts[loadedCount];
                if (ghost.DataVersion < TargetDataVersion) {
                    ++legacyCount;
                    totalLegacyMoves += moveCounts[loadedCount];
                }
                Log("AUDIT|LOADED|" $ packageNames[i] $ "." $ objectName $ "|Version="
                    $ string(ghost.DataVersion) $ "|Moves=" $ string(moveCounts[loadedCount]));
                ++loadedCount;
            }

            if (loadedCount == firstObjectIndex) {
                Log("AUDIT|LOAD_FAILED|" $ packageNames[i]);
            }
            continue;
        }

        moveCount = ghost.GetMoveCount();
        ghostData[loadedCount] = ghost;
        objectNames[loadedCount] = "BTGhost";
        dataVersions[loadedCount] = ghost.DataVersion;
        moveCounts[loadedCount] = moveCount;
        legacyPayloadBytes[loadedCount] = moveCount * 42;
        totalAllMoves += moveCount;
        if (ghost.DataVersion < TargetDataVersion) {
            ++legacyCount;
            totalLegacyMoves += moveCount;
        }
        Log("AUDIT|LOADED|" $ packageNames[i] $ "|Version=" $ string(ghost.DataVersion)
            $ "|Moves=" $ string(moveCount));
        ++loadedCount;
    }
    Log("AUDIT|LOAD_SUMMARY|Loaded=" $ string(loadedCount) $ "|Legacy=" $ string(legacyCount)
        $ "|LegacyMoves=" $ string(totalLegacyMoves) $ "|AllMoves=" $ string(totalAllMoves));

    if (mode == "load") {
        Log("AUDIT|END|Loaded=" $ string(loadedCount));
        return 0;
    }

    if (mode == "legacy" || mode == "audit") {
        for (pass = 0; pass < decodePassCount; ++pass) {
            for (i = 0; i < loadedCount; ++i) {
                if (dataVersions[i] >= TargetDataVersion) {
                    continue;
                }
                for (j = 0; j < moveCounts[i]; ++j) {
                    ghostData[i].GetMoveData(j, frame);
                    legacyChecksum += frame.Location.X + frame.Velocity.X + frame.Acceleration.X
                        + frame.Rotation.Yaw + ghostData[i].GetFrameHealth(j);
                }
            }
        }
        Log("AUDIT|LEGACY_DECODE|Passes=" $ string(decodePassCount)
            $ "|Moves=" $ string(totalLegacyMoves * decodePassCount)
            $ "|Checksum=" $ string(legacyChecksum));
    }

    bConvert = mode == "convert" || mode == "v6" || mode == "audit";
    if (bConvert) {
        for (i = 0; i < loadedCount; ++i) {
            if (dataVersions[i] < TargetDataVersion && ghostData[i].UpgradeData()) {
                ++upgradedCount;
                totalConvertedMoves += moveCounts[i];
            }
        }
        Log("AUDIT|CONVERSION|Ghosts=" $ string(upgradedCount) $ "|Moves=" $ string(totalConvertedMoves));
    }

    if (mode == "v6" || mode == "audit") {
        for (pass = 0; pass < decodePassCount; ++pass) {
            for (i = 0; i < loadedCount; ++i) {
                if (mode == "audit" && dataVersions[i] >= TargetDataVersion) {
                    continue;
                }
                for (j = 0; j < moveCounts[i]; ++j) {
                    ghostData[i].GetMoveData(j, frame);
                    v6Checksum += frame.Location.X + frame.Velocity.X + frame.Acceleration.X
                        + frame.Rotation.Yaw + ghostData[i].GetFrameHealth(j);
                }
            }
        }
        decodeMoveCount = totalAllMoves;
        if (mode == "audit") {
            decodeMoveCount = totalLegacyMoves;
        }
        Log("AUDIT|V6_DECODE|Passes=" $ string(decodePassCount)
            $ "|Moves=" $ string(decodeMoveCount * decodePassCount)
            $ "|Checksum=" $ string(v6Checksum));
    }

    if (mode == "audit") {
        Log("AUDIT|EQUIVALENCE|Matches=" $ string(legacyChecksum == v6Checksum));
        for (i = 0; i < loadedCount; ++i) {
            ghost = ghostData[i];
            velocityCount = ghost.VelocityFrames.Length;
            accelerationCount = ghost.AccelerationFrames.Length;
            rotationCount = ghost.GetSavedRotationCount();
            newPayloadBytes = ghost.Moves.Length * 24 + ghost.PackedMoveLocations.Length * 12
                + ghost.PackedMoveIndices.Length + velocityCount * 12 + accelerationCount * 12
                + ghost.RotationFrames.Length * 12 + ghost.GetEventCount() * 8 + ghost.Timeline.HealthFrames.Length * 8
                + ghost.DeltaPositions.Bytes.Length + ghost.DeltaRotations.Bytes.Length
                + 4*(ghost.DeltaPositions.ByteOffsets.Length + ghost.DeltaPositions.LiteralOffsets.Length
                    + ghost.DeltaPositions.Literals.Length + ghost.DeltaRotations.ByteOffsets.Length);
            if (legacyPayloadBytes[i] > 0) {
                payloadRatio = float(newPayloadBytes) / float(legacyPayloadBytes[i]);
            } else {
                payloadRatio = 0.0;
            }
        Log("AUDIT|RESULT|" $ packageNames[i] $ "." $ objectNames[i] $ "|OldVersion=" $ string(dataVersions[i])
                $ "|Moves=" $ string(moveCounts[i]) $ "|LegacyPayloadBytes=" $ string(legacyPayloadBytes[i])
                $ "|V6PayloadBytes=" $ string(newPayloadBytes) $ "|V6ToLegacy=" $ string(payloadRatio)
                $ "|VelocityFrames=" $ string(velocityCount) $ "|AccelerationFrames=" $ string(accelerationCount)
                $ "|RotationFrames=" $ string(rotationCount));
        }
    }

    Log("AUDIT|END|Loaded=" $ string(loadedCount) $ "|ConvertedMoves=" $ string(totalConvertedMoves));
    return 0;
}

defaultproperties
{
    HelpCmd="BTGhostFormatAudit"
    HelpOneLiner="Measures legacy ghost loading, conversion, and v6 playback decoding."
    HelpUsage="[audit|load|legacy|convert|v6]|[passes]|PackageA;PackageB;..."
    ShowErrorCount=true
}
