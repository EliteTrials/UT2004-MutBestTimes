@echo off
setlocal

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Scripts\Upload-MutBestTimes.ps1" %*
set "bt_upload_status=%errorlevel%"
exit /b %bt_upload_status%
