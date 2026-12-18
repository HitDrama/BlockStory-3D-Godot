# RC02 wide workspace; isolated project. Windows PowerShell 5.1. No changes to V0.18.
$ErrorActionPreference = 'Stop'
$pkg = Split-Path -Parent $PSScriptRoot
$dev = 'C:\BlockStory3D_Dev'
$root = Join-Path $dev 'studio-rc'
$engine = Join-Path $root 'engine-v1.0-rc30'
$project = Join-Path $engine 'project'
$stamp = (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [guid]::NewGuid().ToString('N').Substring(0,8)
$report = Join-Path $root ('reports\' + $stamp)
$log = Join-Path $report 'launcher.txt'
$rc = 1
function Say([string]$s) { Write-Host $s; Add-Content -LiteralPath $log -Value $s -Encoding UTF8 }
function Check-Manifest([string]$base,$entries) {
    foreach ($e in $entries) {
        $rel = [string]$e.path
        if ($rel -notmatch '^project/' -or $rel -match '(^|/)\.\.?(/|$)|[:\\]') { throw ('Unsafe path: ' + $rel) }
        $p = Join-Path $base $rel
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw ('Missing: ' + $p) }
        if ((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLowerInvariant() -ne [string]$e.sha256) { throw ('Hash mismatch: ' + $p) }
    }
}
try {
    New-Item -ItemType Directory -Path $report -Force | Out-Null
    Say 'BLOCKSTORY STUDIO V1.0 RC30 - lazy 3D preview: loading JSON and changing speed no longer rebuilds scenes; previous versions untouched'
    $manifest = Get-Content -LiteralPath (Join-Path $pkg 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Check-Manifest $pkg $manifest.files
    Say ('PACKAGE=PASS files=' + @($manifest.files).Count)
    # RC19 needs Godot 4.6.3 (IK modifiers, retarget). Official build from GitHub, pinned SHA-512.
    # Godot 4.3 in dependencies\godot-runtime stays untouched for RC18X and older versions.
    $rt46 = Join-Path $dev 'dependencies\godot-runtime-4.6.3'
    $gui = Join-Path $rt46 'Godot_v4.6.3-stable_win64.exe'
    $sha463 = 'd44ea7ef5bab754cacd49d581b6062836b2eea12a82e1d183aebfad9cd8c7db2bd82513337bd657d6d2d5c04d46239c0570b029faf1343e81e8a2fa7b85dd83b'
    if (-not (Test-Path -LiteralPath $gui -PathType Leaf)) {
        Say 'GODOT_4.6.3: downloading the official build from github.com (about 75 MB)'
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $zipTmp = Join-Path $env:TEMP ('godot463_' + $stamp + '.zip')
        Invoke-WebRequest -Uri 'https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_win64.exe.zip' -OutFile $zipTmp -UseBasicParsing
        $h463 = (Get-FileHash -LiteralPath $zipTmp -Algorithm SHA512).Hash.ToLowerInvariant()
        if ($h463 -ne $sha463) { Remove-Item -LiteralPath $zipTmp -Force; throw 'Godot 4.6.3 download failed the SHA-512 check; nothing installed.' }
        $stg463 = Join-Path $dev ('dependencies\staging_godot463_' + $stamp)
        Expand-Archive -LiteralPath $zipTmp -DestinationPath $stg463 -Force
        if (-not (Test-Path -LiteralPath (Join-Path $stg463 'Godot_v4.6.3-stable_win64.exe') -PathType Leaf)) { throw 'Godot 4.6.3 archive layout unexpected' }
        Move-Item -LiteralPath $stg463 -Destination $rt46
        Remove-Item -LiteralPath $zipTmp -Force
        Say 'GODOT_4.6.3=INSTALLED (SHA-512 verified)'
    } else { Say 'GODOT_4.6.3=PRESENT' }
    $con = Join-Path (Split-Path -Parent $gui) (([IO.Path]::GetFileNameWithoutExtension($gui)) + '_console.exe')
    if (-not (Test-Path -LiteralPath $con -PathType Leaf)) { $con = $gui }
    Say ('GODOT_GUI=' + $gui)
    Say ('GODOT_CONSOLE=' + $con)
    # Keep the native process handle alive via System.Diagnostics.Process.
    # Unlike a re-opened PID from Start-Process this retains the exit status.
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $con
    $psi.Arguments = '--version'
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $vp = New-Object System.Diagnostics.Process
    $vp.StartInfo = $psi
    try {
        if (-not $vp.Start()) { throw 'Could not launch Godot version probe' }
        $null = $vp.Handle
        $ot = $vp.StandardOutput.ReadToEndAsync()
        $et = $vp.StandardError.ReadToEndAsync()
        if (-not $vp.WaitForExit(30000)) { $vp.Kill(); $null = $vp.WaitForExit(5000); throw 'Version check timed out' }
        $vp.WaitForExit()
        $verExit = $vp.ExitCode
        $ver = $ot.GetAwaiter().GetResult()
        $verErr = $et.GetAwaiter().GetResult()
        [IO.File]::WriteAllText((Join-Path $report 'version.txt'),$ver)
        [IO.File]::WriteAllText((Join-Path $report 'version.err.txt'),$verErr)
        Say ('VERSION_EXIT=' + $verExit)
        Say ('VERSION_TEXT=' + $ver.Trim())
        if ($verExit -ne 0) { throw ('Godot version probe failed, exit=' + $verExit) }
        if ($ver -notmatch '^4\.6\.3\.') { throw ('RC19 needs Godot 4.6.3, found ' + $ver.Trim()) }
        Say ('GODOT=PASS ' + $ver.Trim())
    } finally { $vp.Dispose() }
    $ff = Join-Path $dev 'runtime\ffmpeg\bin\ffmpeg.exe'
    if (-not (Test-Path -LiteralPath $ff -PathType Leaf)) { $fc = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue; if ($fc) { $ff = $fc.Source } else { $ff = '' } }
    if ($ff) { $env:PATH = (Split-Path -Parent $ff) + ';' + $env:PATH; Say ('FFMPEG=' + $ff) } else { Say 'FFMPEG=NOT FOUND; video export may fail' }
    if (-not (Test-Path -LiteralPath $engine)) {
        $stage = Join-Path $root ('staging_' + $stamp)
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $pkg 'project') -Destination $stage -Recurse
        Check-Manifest $stage $manifest.files
        Move-Item -LiteralPath $stage -Destination $engine
        Say ('INSTALLED_RC=' + $engine)
    } else {
        Check-Manifest $engine $manifest.files
        Say 'RC_ALREADY_PRESENT=PASS; reused without overwriting'
    }
    # Independent integrations. Failure never overwrites or blocks the core engine.
    try {
        $python = $null
        $py = Get-Command py.exe -ErrorAction SilentlyContinue
        if ($py) {
            foreach ($version in @('-3.11','-3.12','-3.10')) {
                $candidate = & $py.Source $version -c "import sys,struct; assert struct.calcsize('P')==8; print(sys.executable)" 2>$null
                if ($LASTEXITCODE -eq 0 -and $candidate -and (Test-Path -LiteralPath ([string]($candidate | Select-Object -Last 1)))) { $python = [string]($candidate | Select-Object -Last 1); break }
            }
        }
        if (-not $python) {
            $cmd = Get-Command python.exe -ErrorAction SilentlyContinue
            if ($cmd -and $cmd.Source -notmatch 'WindowsApps') { $python = $cmd.Source }
        }
        if ($python) {
            Say ('INTEGRATION_PYTHON=' + $python)
            $script = Join-Path $project 'integrations\batch_setup.py'
            $ba = '"' + $script + '" --engine "' + $engine + '" --report "' + $report + '" --godot "' + $con + '"'
            $bp = Start-Process -FilePath $python -ArgumentList $ba -WindowStyle Hidden -RedirectStandardOutput (Join-Path $report 'batch.out.txt') -RedirectStandardError (Join-Path $report 'batch.err.txt') -PassThru
            $null = $bp.Handle
            $batchWatch = [Diagnostics.Stopwatch]::StartNew()
            while (-not $bp.WaitForExit(5000)) {
                Say ('Integration batch active: ' + [int]$batchWatch.Elapsed.TotalSeconds + 's (module logs in report)')
                if ($batchWatch.Elapsed.TotalSeconds -gt 1200) { Stop-Process -Id $bp.Id -Force; throw 'Integration batch timeout' }
            }
            $bp.WaitForExit()
            Say ('BATCH_EXIT=' + $bp.ExitCode)
        } else { Say 'INTEGRATIONS=SKIP Python not detected; core remains available'; '{"status":"SKIP","reason":"Python not detected"}' | Set-Content -LiteralPath (Join-Path $report 'integration_status.json') -Encoding UTF8 }
    } catch { Say ('INTEGRATIONS=FAIL ' + $_.Exception.Message) }
    # RC26.1b: Godot 4.6 sometimes crashes while QUITTING after a finished import (0xC0000005). Retry; a crash after a
    # complete import log with no script errors is accepted (the import itself is done and cached).
    $importOk = $false
    for ($try = 1; $try -le 3 -and -not $importOk; $try++) {
        $argsLine = '--headless --path "' + $project + '" --import --log-file "' + (Join-Path $report ('import' + $try + '.godot.log')) + '"'
        Say ('IMPORT: checking project scripts and assets (attempt ' + $try + ')')
        $ip = Start-Process -FilePath $con -ArgumentList $argsLine -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput (Join-Path $report ('import' + $try + '.out.txt')) -RedirectStandardError (Join-Path $report ('import' + $try + '.err.txt')) -PassThru
        $null = $ip.Handle
        $watch = [Diagnostics.Stopwatch]::StartNew()
        while (-not $ip.WaitForExit(5000)) {
            Say ('IMPORT active: ' + [int]$watch.Elapsed.TotalSeconds + 's')
            if ($watch.Elapsed.TotalSeconds -gt 600) { Stop-Process -Id $ip.Id -Force; throw 'Import timed out' }
        }
        $ip.WaitForExit()
        $fatal = @(Get-ChildItem -LiteralPath $report -File | Where-Object { $_.Name -like ('import' + $try + '.*') } | Select-String -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script')
        $logFile = Join-Path $report ('import' + $try + '.godot.log')
        $complete = (Test-Path -LiteralPath $logFile) -and ((Get-Content -LiteralPath $logFile -Raw -ErrorAction SilentlyContinue) -match 'loading_editor_layout')
        Say ('IMPORT_EXIT=' + $ip.ExitCode + ' script_errors=' + $fatal.Count + ' log_complete=' + $complete)
        if ($fatal.Count -gt 0) { throw 'Import failed (script errors); inspect report.' }
        if ($null -ne $ip.ExitCode -and $ip.ExitCode -eq 0) { $importOk = $true }
        elseif ($complete -and $try -ge 2) { Say 'IMPORT=WARN Godot crashed while quitting after a complete import; accepted'; $importOk = $true }
        else { Start-Sleep -Seconds 2 }
    }
    if (-not $importOk) { throw 'Import failed; inspect report.' }
    Say 'IMPORT=PASS'
    Say 'COLLISION_CORE: standalone runtime checks'
    $testOut = Join-Path $report 'collision_core.out.txt'
    $testErr = Join-Path $report 'collision_core.err.txt'
    $testArgs = '--headless --path "' + $project + '" --script res://scripts/tests/collision_core_test.gd'
    $tp = Start-Process -FilePath $con -ArgumentList $testArgs -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput $testOut -RedirectStandardError $testErr -PassThru
    $null = $tp.Handle
    if (-not $tp.WaitForExit(120000)) { Stop-Process -Id $tp.Id -Force; throw 'Collision core tests timed out' }
    $tp.WaitForExit()
    $testExit = $tp.ExitCode
    $testMarker = Select-String -LiteralPath $testOut -Pattern '^COLLISION_CORE_RESULT PASS checks=17 failures=0$'
    $testFatal = @(Select-String -Path @($testOut,$testErr) -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get index|Invalid set index')
    Say ('COLLISION_CORE_TEST_EXIT=' + $testExit + ' errors=' + $testFatal.Count)
    if ($null -eq $testExit -or $testExit -ne 0 -or -not $testMarker -or $testFatal.Count -gt 0) { throw 'Collision core runtime checks failed. RC17B remains available.' }
    Say 'COLLISION_CORE_TEST=PASS'
    Say 'MOTION_QUALITY: standalone runtime checks'
    $mOut = Join-Path $report 'motion_quality.out.txt'
    $mErr = Join-Path $report 'motion_quality.err.txt'
    $mArgs = '--headless --path "' + $project + '" --script res://scripts/tests/motion_quality_test.gd'
    $mp = Start-Process -FilePath $con -ArgumentList $mArgs -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput $mOut -RedirectStandardError $mErr -PassThru
    $null = $mp.Handle
    if (-not $mp.WaitForExit(120000)) { Stop-Process -Id $mp.Id -Force; throw 'Motion quality tests timed out' }
    $mp.WaitForExit()
    $mMarker = Select-String -LiteralPath $mOut -Pattern '^MOTION_QUALITY_RESULT PASS checks=29 failures=0$'
    $mFatal = @(Select-String -Path @($mOut,$mErr) -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get index|Invalid set index')
    Say ('MOTION_QUALITY_TEST_EXIT=' + $mp.ExitCode + ' errors=' + $mFatal.Count)
    if ($null -eq $mp.ExitCode -or $mp.ExitCode -ne 0 -or -not $mMarker -or $mFatal.Count -gt 0) { throw 'Motion quality runtime checks failed. RC17X remains available.' }
    Say 'MOTION_QUALITY_TEST=PASS'
    Say 'MOTION_BAKE: standalone runtime checks'
    $bOut = Join-Path $report 'motion_bake.out.txt'
    $bErr = Join-Path $report 'motion_bake.err.txt'
    $bp2 = Start-Process -FilePath $con -ArgumentList ('--headless --path "' + $project + '" --script res://scripts/tests/motion_bake_test.gd') -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput $bOut -RedirectStandardError $bErr -PassThru
    $null = $bp2.Handle
    if (-not $bp2.WaitForExit(120000)) { Stop-Process -Id $bp2.Id -Force; throw 'Motion bake tests timed out' }
    $bp2.WaitForExit()
    $bMarker = Select-String -LiteralPath $bOut -Pattern '^MOTION_BAKE_RESULT PASS checks=10 failures=0$'
    $bFatal = @(Select-String -Path @($bOut,$bErr) -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get index|Invalid set index')
    Say ('MOTION_BAKE_TEST_EXIT=' + $bp2.ExitCode + ' errors=' + $bFatal.Count)
    if ($null -eq $bp2.ExitCode -or $bp2.ExitCode -ne 0 -or -not $bMarker -or $bFatal.Count -gt 0) { throw 'Motion bake runtime checks failed. RC18X remains available.' }
    Say 'MOTION_BAKE_TEST=PASS'
    foreach ($tt in @(@('retarget_test','RETARGET_RESULT PASS checks=10 failures=0'),@('glb_retarget_test','GLB_RETARGET_RESULT PASS checks=8 failures=0'),@('sfx_duck_test','SFX_DUCK_RESULT PASS checks=4 failures=0'),@('license_test','LICENSE_RESULT PASS checks=10 failures=0'),@('pro_features_test','PRO_FEATURES_RESULT PASS checks=17 failures=0'),@('city_vertical_test','CITY_VERTICAL_RESULT PASS checks=20 failures=0'),@('capcut_test','CAPCUT_RESULT PASS checks=16 failures=0'),@('voice_tempo_test','VOICE_TEMPO_RESULT PASS checks=17 failures=0'),@('horror_test','HORROR_RESULT PASS checks=25 failures=0'))) {
        $tOut = Join-Path $report ($tt[0] + '.out.txt')
        $tErr = Join-Path $report ($tt[0] + '.err.txt')
        $tp = Start-Process -FilePath $con -ArgumentList ('--headless --path "' + $project + '" --script res://scripts/tests/' + $tt[0] + '.gd') -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput $tOut -RedirectStandardError $tErr -PassThru
        $null = $tp.Handle
        if (-not $tp.WaitForExit(180000)) { Stop-Process -Id $tp.Id -Force; throw ($tt[0] + ' timed out') }
        $tp.WaitForExit()
        $tMarker = Select-String -LiteralPath $tOut -Pattern ('^' + [regex]::Escape($tt[1]) + '(\s.*)?$')
        $tFatal = @(Select-String -Path @($tOut,$tErr) -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get index|Invalid set index')
        Say ($tt[0].ToUpper() + '_EXIT=' + $tp.ExitCode + ' errors=' + $tFatal.Count)
        if ($null -eq $tp.ExitCode -or $tp.ExitCode -ne 0 -or -not $tMarker -or $tFatal.Count -gt 0) { throw ($tt[0] + ' failed. Older versions remain available.') }
        Say ($tt[0].ToUpper() + '=PASS')
    }
    $benchDir = Join-Path $report 'motion_bench'
    if (-not (Test-Path -LiteralPath (Join-Path $root 'motion_bench_done_rc19.txt'))) {
        Say 'MOTION_BENCH: every frame of the review film at 60 fps, render path and seek path (about 2-6 min)'
        $mbOut = Join-Path $report 'motion_bench.out.txt'
        $mbErr = Join-Path $report 'motion_bench.err.txt'
        $mbp = Start-Process -FilePath $con -ArgumentList ('--headless --path "' + $project + '" -- --motion-bench=res://samples/scenes.rc17c_collision_review.json --report-dir="' + $benchDir + '"') -WindowStyle Hidden -WorkingDirectory $project -RedirectStandardOutput $mbOut -RedirectStandardError $mbErr -PassThru
        $null = $mbp.Handle
        $mw = [Diagnostics.Stopwatch]::StartNew()
        while (-not $mbp.WaitForExit(5000)) {
            $pct = 0
            $pfile = Join-Path $benchDir 'motion_bench_progress.txt'
            if (Test-Path -LiteralPath $pfile) {
                $ptxt = (Get-Content -LiteralPath $pfile -Raw -ErrorAction SilentlyContinue)
                if ($ptxt -match '^(sequential|seek) (\d+) (\d+)') { $pct = [int](50.0 * [double]$Matches[2] / [double]$Matches[3]) + $(if ($Matches[1] -eq 'seek') {50} else {0}) }
            }
            Say ('MOTION_BENCH ' + $pct + '% (' + [int]$mw.Elapsed.TotalSeconds + 's)')
            if ($mw.Elapsed.TotalSeconds -gt 1500) { Stop-Process -Id $mbp.Id -Force; break }
        }
        $tot = @(Select-String -LiteralPath $mbOut -Pattern '^MOTION_BENCH_TOTALS ' -ErrorAction SilentlyContinue)
        if ($tot.Count -gt 0) { Say ('MOTION_BENCH=DONE ' + $tot[0].Line.Substring(20)); 'done' | Set-Content -LiteralPath (Join-Path $root 'motion_bench_done_rc19.txt') -Encoding ASCII } else { Say 'MOTION_BENCH=INCOMPLETE (core remains available; see motion_bench.err.txt)' }
    } else { Say 'MOTION_BENCH=SKIP already measured on this PC (delete motion_bench_done_rc19.txt to repeat)' }
    # RC19: a launcher in the root folder and on the Desktop, so Studio opens later without the installer
    try {
        # RC23: one fixed launcher + one fixed Desktop shortcut that always open the newest installed version
        $batText = "@echo off`r`nstart `"`" `"" + $gui + "`" --path `"" + $project + "`"`r`n"
        foreach ($bn in @('MO_BLOCKSTORY_STUDIO.bat', 'MO_BLOCKSTORY_STUDIO_RC30.bat')) {
            [IO.File]::WriteAllText((Join-Path $dev $bn), $batText, (New-Object System.Text.ASCIIEncoding))
        }
        Say ('OPEN_LAUNCHER=' + (Join-Path $dev 'MO_BLOCKSTORY_STUDIO.bat'))
        $desk = [Environment]::GetFolderPath('Desktop')
        if ($desk) {
            $ws = New-Object -ComObject WScript.Shell
            $lnk = $ws.CreateShortcut((Join-Path $desk 'BlockStory Studio.lnk'))
            $lnk.TargetPath = $gui
            $lnk.Arguments = '--path "' + $project + '"'
            $lnk.WorkingDirectory = $project
            $lnk.Description = 'BlockStory 3D Studio RC30 (newest)'
            $icoPath = Join-Path $project 'brand\blockstory.ico'
            if (Test-Path -LiteralPath $icoPath) { $lnk.IconLocation = $icoPath }
            $lnk.Save()
            Say 'DESKTOP_SHORTCUT=BlockStory Studio.lnk (always the newest version)'
        }
    } catch { Say ('OPEN_LAUNCHER=ERROR ' + $_.Exception.Message) }
    Say 'Opening Studio UI. Close Studio normally to collect report.'
    $sp = Start-Process -FilePath $gui -ArgumentList ('--path "' + $project + '" --log-file "' + (Join-Path $report 'studio.godot.log') + '"') -WorkingDirectory $project -PassThru
    $null = $sp.Handle
    Say ('STUDIO_PID=' + $sp.Id)
    $sp.WaitForExit()
    Say ('STUDIO_EXIT=' + $sp.ExitCode)
    $studioLog = Join-Path $report 'studio.godot.log'
    $uiErrors = @()
    if (Test-Path -LiteralPath $studioLog) {
        $uiErrors = @(Select-String -LiteralPath $studioLog -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get index|Invalid set index')
        Say ('STUDIO_SCRIPT_ERRORS=' + $uiErrors.Count)
    } else { Say 'STUDIO_LOG=NOT FOUND' }
    if ($null -eq $sp.ExitCode -or $sp.ExitCode -ne 0 -or $uiErrors.Count -gt 0) { $rc = 1 } else { $rc = 0 }
    Say ('LAUNCH_RESULT=' + $(if ($rc -eq 0) {'PROCESS_EXIT_OK (UI not independently verified)'} else {'FAIL'}))
    # RC18X: attach the production report of any render made in this session (no need to send it separately)
    try {
        $since = $sp.StartTime
        $prodDir = Join-Path $root 'reports\production'
        $prod = @()
        if (Test-Path -LiteralPath $prodDir) { $prod = @(Get-ChildItem -LiteralPath $prodDir -Filter 'BAO_CAO_SAN_XUAT_RC26_*.zip' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since } | Sort-Object LastWriteTime -Descending) }
        if ($prod.Count -eq 0) { $prod = @(Get-ChildItem -LiteralPath $dev -Recurse -Filter 'BAO_CAO_SAN_XUAT_RC26.zip' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since } | Sort-Object LastWriteTime -Descending) }
        if ($prod.Count -gt 0) {
            Copy-Item -LiteralPath $prod[0].FullName -Destination (Join-Path $report 'BAO_CAO_SAN_XUAT_RC26.zip') -Force
            Say ('PRODUCTION_REPORT=ATTACHED ' + $prod[0].DirectoryName)
        } else { Say 'PRODUCTION_REPORT=NONE (no render finished in this session)' }
    } catch { Say ('PRODUCTION_REPORT=ERROR ' + $_.Exception.Message) }
} catch {
    Say ('FAIL: ' + $_.Exception.Message)
    $rc = 1
} finally {
    if (Test-Path -LiteralPath $report) {
        $zip = Join-Path $dev ('BAO_CAO_BLOCKSTORY_RC30_' + $stamp + '.zip')
        Compress-Archive -Path (Join-Path $report '*') -DestinationPath $zip -Force
        Write-Host ('REPORT=' + $zip)
        Start-Process explorer.exe -ArgumentList ('/select,"' + $zip + '"')
    }
}
exit $rc
