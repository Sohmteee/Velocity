Write-Host "Migrating E:\Bomach Projects over to V:..." -ForegroundColor Cyan
# /E = copy subdirs, /MOVE = move files and dirs, /MT:16 = multithreaded (fast!)
robocopy "E:\Bomach Projects" "V:\Bomach Projects" /E /MOVE /MT:16

Write-Host "`nMigrating E:\Coding Projects over to V:..." -ForegroundColor Cyan
robocopy "E:\Coding Projects" "V:\Coding Projects" /E /MOVE /MT:16

Write-Host "`nMigration complete!" -ForegroundColor Green
