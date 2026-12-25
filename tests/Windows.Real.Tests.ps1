# The parts in src/windows on a real Windows test machine. Runs only on GitHub's machines.

BeforeDiscovery {
    $onTestMachine = $env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT'
    $onWindows11 = $false
    # Windows Server 2022 comes without WinGet.
    $noWinget = $false
    if ($onTestMachine) {
        $system = Get-CimInstance -ClassName Win32_OperatingSystem
        $onWindows11 = $system.ProductType -eq 1 -and [int]$system.BuildNumber -ge 22000
        $noWinget = [int]$system.BuildNumber -eq 20348
    }
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/ez-util.lib.ps1')
    function New-TestFile([string]$Path, [string]$Text) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force | Out-Null
        [IO.File]::WriteAllText($Path, $Text)
    }
}

AfterAll {
    Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Removing apps for real' -Skip:(-not $onWindows11) {
    BeforeAll {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
    }

    It 'removes <app> and new accounts do not get it' -ForEach @(
        @{ app = 'Clipchamp'; package = 'Clipchamp.Clipchamp' }, @{ app = 'Solitaire'; package = 'Microsoft.MicrosoftSolitaireCollection' }) {
        $result = @(Remove-EuApp -Name $app)
        $result.Count | Should -Be 1
        $result[0].Status | Should -BeIn 'done', 'skipped' -Because $result[0].Detail
        @(Get-AppxPackage -AllUsers -Name $package | Where-Object { Test-EuStillInstalled $_ }).Count | Should -Be 0
        @(Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -eq $package }).Count | Should -Be 0
    }

    It 'skips an app that is not there' {
        (Remove-EuApp -Name 'Netflix').Status | Should -Be 'skipped'
    }
}

Describe 'OneDrive copy on a fake folder' -Skip:(-not $onTestMachine) {
    BeforeAll {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $root = 'HKCU:\Software\EzUtilTest'
        $explorer = "$root\Software\Microsoft\Windows\CurrentVersion\Explorer"
        $base = Join-Path $env:LOCALAPPDATA 'Temp\ezutiltest-onedrive'
    }
    BeforeEach {
        New-Item -Path "$explorer\User Shell Folders" -Force | Out-Null
        New-Item -Path "$explorer\Shell Folders" -Force | Out-Null
        foreach ($pair in @(@('Desktop', 'Desktop'), @('Personal', 'Documents'), @('My Pictures', 'Pictures'))) {
            New-TestFile "$base\OneDrive\$($pair[1])\file.txt" $pair[1]
            New-ItemProperty -LiteralPath "$explorer\User Shell Folders" -Name $pair[0] -Value "$base\OneDrive\$($pair[1])" -PropertyType ExpandString -Force | Out-Null
        }
    }
    AfterEach {
        Remove-Item -LiteralPath $base -Recurse -Force
        Remove-Item -LiteralPath $root -Recurse -Force
    }

    It 'copies the files and points the folders home' {
        (Copy-EuOneDriveFile -Root $root -ProfilePath $base).Status | Should -Be 'ok'
        foreach ($leaf in 'Desktop', 'Documents', 'Pictures') {
            Get-Content "$base\$leaf\file.txt" | Should -Be $leaf
            Test-Path "$base\OneDrive\$leaf\file.txt" | Should -BeTrue
        }
        $value = Get-EuRegistryValue -Path "$explorer\User Shell Folders" -Name 'Personal'
        $value.Value | Should -Be '%USERPROFILE%\Documents'
        $value.ValueKind | Should -Be 'ExpandString'
        (Get-EuRegistryValue -Path "$explorer\Shell Folders" -Name 'My Pictures').Value | Should -Be "$base\Pictures"
    }

    It 'empties the old folder afterwards, also the read-only folders Windows makes' {
        New-TestFile "$base\OneDrive\Projects\deep\plan.txt" 'plan'
        New-TestFile "$base\OneDrive\Documents\desktop.ini" 'looks'
        [IO.File]::SetAttributes("$base\OneDrive\Documents\desktop.ini", 'Hidden, System')
        [IO.File]::SetAttributes("$base\OneDrive\Projects\deep\plan.txt", 'ReadOnly')
        (Get-Item -LiteralPath "$base\OneDrive\Documents").Attributes = 'Directory, ReadOnly'
        $result = Copy-EuOneDriveFile -Root $root -ProfilePath $base
        @(Get-EuFolderStillUsed -Root $root -ProfilePath $base -Folders "$base\OneDrive") | Should -BeNullOrEmpty
        Clear-EuOneDriveFolder -Copies $result.Copies -Folders "$base\OneDrive" | Should -BeNullOrEmpty
        Test-Path "$base\OneDrive" | Should -BeFalse
        Get-Content "$base\Documents\From OneDrive\Projects\deep\plan.txt" | Should -Be 'plan'
        Get-Content "$base\Pictures\file.txt" | Should -Be 'Pictures'
    }

    It 'never deletes a file whose copy is that same file' {
        New-TestFile "$base\OneDrive\Only\one.txt" 'the only one'
        New-Item -ItemType Junction -Path "$base\Linked" -Target "$base\OneDrive\Only" | Out-Null
        $same = [pscustomobject]@{ From = "$base\OneDrive\Only\one.txt"; To = "$base\Linked\one.txt" }
        { Remove-EuOriginal -From $same.From -To $same.To } | Should -Throw
        $null = Clear-EuOneDriveFolder -Copies $same -Folders "$base\OneDrive"
        Get-Content -LiteralPath $same.From | Should -Be 'the only one'
        [IO.Directory]::Delete("$base\Linked")
    }

    It 'notices a folder that Windows still looks for in OneDrive' {
        New-ItemProperty -LiteralPath "$explorer\User Shell Folders" -Name 'Favorites' -Value "$base\OneDrive\Favorites" -PropertyType ExpandString -Force | Out-Null
        $null = Copy-EuOneDriveFile -Root $root -ProfilePath $base
        Get-EuFolderStillUsed -Root $root -ProfilePath $base -Folders "$base\OneDrive" | Should -Be 'Favorites'
    }

    It 'asks Windows to keep a file on this device' {
        $file = "$base\OneDrive\Pictures\file.txt"
        Mock Get-Process { 'OneDrive' }
        Wait-EuOneDriveDownload -Files $file -PauseMs 10 | Should -BeTrue
        ([int][IO.File]::GetAttributes($file) -band 0x80000) | Should -Be 0x80000
        # The machine has no OneDrive to download this one, so waiting has to end by itself.
        Mock Test-EuOnlineOnly { $true }
        Wait-EuOneDriveDownload -Files $file -PauseMs 10 -StallSec 1 | Should -BeFalse
    }

    It 'leaves the folders as they were when a file is locked' {
        $lock = [IO.File]::Open("$base\OneDrive\Documents\file.txt", 'Open', 'Read', 'None')
        try { $result = Copy-EuOneDriveFile -Root $root -ProfilePath $base }
        finally { $lock.Close() }
        $result.Status | Should -Be 'failed'
        (Get-EuRegistryValue -Path "$explorer\User Shell Folders" -Name 'Desktop').Value | Should -Be "$base\OneDrive\Desktop"
    }

    It 'does not count a OneDrive setting that holds the whole profile' {
        New-Item -Path "$root\Environment" -Force | Out-Null
        New-ItemProperty -LiteralPath "$root\Environment" -Name 'OneDrive' -Value $base -Force | Out-Null
        @(Get-EuOneDriveFolder -Root $root -ProfilePath $base) | Should -Be "$base\OneDrive"
    }

    It 'copies nothing when a file is only online' {
        [IO.File]::SetAttributes("$base\OneDrive\Pictures\file.txt", [IO.FileAttributes]::Offline)
        (Copy-EuOneDriveFile -Root $root -ProfilePath $base).Status | Should -Be 'online'
        Test-Path "$base\Documents\file.txt" | Should -BeFalse
    }

    It 'blocks deleting and takes the block off again' {
        Mock Get-EuOneDriveExe { }
        Mock Invoke-EuTool { Test-EuDeleteBlock -Path "$base\OneDrive" -Ours | Should -BeTrue }
        Invoke-EuOneDriveUninstall -Uninstaller ([pscustomobject]@{ File = 'none'; Arguments = @() }) -Folders "$base\OneDrive"
        Test-EuDeleteBlock -Path "$base\OneDrive" | Should -BeFalse
    }

    It 'takes off a block that an earlier try left behind, and only that one' {
        $icacls = "$env:SystemRoot\System32\icacls.exe"
        & $icacls "$base\OneDrive" /deny '*S-1-1-0:(OI)(CI)(DE,DC)' | Out-Null
        @(Remove-EuOldDeleteBlock -Folders "$base\OneDrive") | Should -Be "$base\OneDrive"
        Test-EuDeleteBlock -Path "$base\OneDrive" | Should -BeFalse
        & $icacls "$base\OneDrive" /deny '*S-1-1-0:(X)' | Out-Null
        try {
            @(Remove-EuOldDeleteBlock -Folders "$base\OneDrive") | Should -BeNullOrEmpty
            Test-EuDeleteBlock -Path "$base\OneDrive" | Should -BeTrue
        }
        finally { & $icacls "$base\OneDrive" /remove:d '*S-1-1-0' | Out-Null }
    }

    It 'knows a file Microsoft signed' {
        foreach ($name in 'icacls.exe', 'OneDriveSetup.exe') {
            $path = "$env:SystemRoot\System32\$name"
            if (Test-Path -LiteralPath $path) { Test-EuMicrosoftFile -Path $path | Should -BeTrue -Because $name }
        }
        Test-EuMicrosoftFile -Path "$base\OneDrive\Documents\file.txt" | Should -BeFalse
    }
}

Describe 'Clearing a fake temp folder' -Skip:(-not $onTestMachine) {
    It 'leaves locked files, junction targets and Downloads' {
        Initialize-Eu
        $base = Join-Path $env:LOCALAPPDATA 'Temp\ezutiltest-temp'
        New-TestFile "$base\Temp\old.txt" 'old'
        New-TestFile "$base\Temp\held.txt" 'held'
        New-TestFile "$base\Downloads\keep.txt" 'keep'
        New-Item -ItemType Junction -Path "$base\Temp\jump" -Value "$base\Downloads" | Out-Null
        $lock = [IO.File]::Open("$base\Temp\held.txt", 'Open', 'Read', 'None')
        try { $null = Clear-EuFolder -Path "$base\Temp" }
        finally { $lock.Close() }
        Test-Path "$base\Temp\old.txt" | Should -BeFalse
        Test-Path "$base\Temp\held.txt" | Should -BeTrue
        Test-Path "$base\Downloads\keep.txt" | Should -BeTrue
        [IO.Directory]::Delete("$base\Temp\jump")
        Remove-Item -LiteralPath $base -Recurse -Force
    }
}

Describe 'Quick clean for real' -Skip:(-not $onTestMachine) {
    BeforeEach { Initialize-Eu; $global:Eu.Restore = 'declined' }

    It 'clears old temp files, and leaves new ones and files in use' {
        $folders = "$env:LOCALAPPDATA\Temp\ezutiltest-quick", "$env:SystemRoot\Temp\ezutiltest-quick"
        foreach ($folder in $folders) {
            foreach ($name in 'old.txt', 'held.txt') {
                New-TestFile "$folder\$name" $name
                $file = Get-Item -LiteralPath "$folder\$name"
                $file.CreationTime = $file.LastWriteTime = (Get-Date).AddDays(-2)
            }
            New-TestFile "$folder\new.txt" 'new'
        }
        $locks = foreach ($folder in $folders) { [IO.File]::Open("$folder\held.txt", 'Open', 'Read', 'None') }
        try { $result = Invoke-EuCleanup -Id 'temp-files' }
        finally { foreach ($lock in $locks) { $lock.Close() } }
        $result.Status | Should -Be 'done' -Because $result.Detail
        foreach ($folder in $folders) {
            Test-Path -LiteralPath "$folder\old.txt" | Should -BeFalse -Because $folder
            Test-Path -LiteralPath "$folder\held.txt" | Should -BeTrue -Because $folder
            Test-Path -LiteralPath "$folder\new.txt" | Should -BeTrue -Because $folder
            Remove-Item -LiteralPath $folder -Recurse -Force
        }
    }

    It 'empties the Recycle Bin, and does not call an empty one a problem' {
        Add-Type -AssemblyName Microsoft.VisualBasic
        $file = Join-Path $env:USERPROFILE 'ezutiltest-bin.txt'
        New-TestFile $file 'x'
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($file, 'OnlyErrorDialogs', 'SendToRecycleBin')
        Get-EuRecycleCount | Should -BeGreaterThan 0
        (Invoke-EuCleanup -Id 'recycle-bin').Status | Should -Be 'done'
        Get-EuRecycleCount | Should -Be 0
        # Some versions of Windows give an error for an empty bin, others do not.
        (Invoke-EuCleanup -Id 'recycle-bin').Status | Should -BeIn 'done', 'skipped'
    }
}

Describe 'Leftover system files for real' -Skip:(-not $onTestMachine) {
    It 'clears error reports and crash files, and nothing next to them' {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $report = "$env:ProgramData\Microsoft\Windows\WER\ReportArchive\ezutiltest"
        $crash = "$env:SystemRoot\Minidump"
        $had = Test-Path -LiteralPath $crash
        New-TestFile "$report\Report.wer" 'x'
        New-TestFile "$crash\ezutiltest.dmp" 'x'
        New-TestFile "$crash\ezutiltest.txt" 'keep'
        $result = Invoke-EuCleanup -Id 'system-files'
        $result.Status | Should -Be 'done' -Because $result.Detail
        Test-Path -LiteralPath $report | Should -BeFalse
        Test-Path -LiteralPath "$crash\ezutiltest.dmp" | Should -BeFalse
        Test-Path -LiteralPath "$crash\ezutiltest.txt" | Should -BeTrue
        Remove-Item -LiteralPath "$crash\ezutiltest.txt" -Force
        if (-not $had) { Remove-Item -LiteralPath $crash -Force }
    }
}

Describe 'Installs and repairs for real' -Skip:(-not $onTestMachine) {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
    }

    It 'finds every app of the Apps tab in WinGet' -Skip:$noWinget {
        $winget = Get-EuWinget
        foreach ($app in (Get-EuData 'apps').apps) {
            $run = Invoke-EuTool -File $winget -Arguments 'show', '--id', $app.winget, '-e', '--source', 'winget', '--accept-source-agreements', '--disable-interactivity' -AnyExit -TimeoutSec 120
            $run.ExitCode | Should -Be 0 -Because "$($app.name) is $($app.winget)"
        }
    }

    It 'says plainly that WinGet is missing, on a machine without it' -Skip:(-not $noWinget) {
        $result = Install-EuApp -Name '7-Zip' -Id '7zip.7zip'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -Match 'app installer is missing.*Repair app installs'
    }

    It 'installs a small app through WinGet' -Skip:$noWinget {
        $result = Install-EuApp -Name '7-Zip' -Id '7zip.7zip'
        $result.Status | Should -BeIn 'done', 'skipped' -Because $result.Detail
        (Install-EuApp -Name '7-Zip' -Id '7zip.7zip').Status | Should -Be 'skipped'
    }

    It 'changes nothing for the free update sign-up when Windows has no check for it' {
        if (Test-Path -LiteralPath "$env:SystemRoot\System32\ClipESUConsumer.exe") {
            Set-ItResult -Skipped -Because 'this machine has the check'
            return
        }
        $global:Eu.Windows = 10
        $was = @(Get-Service -Name DiagTrack -ErrorAction SilentlyContinue | ForEach-Object { "$($_.StartType) $($_.Status)" })
        $result = Invoke-EuRepair -Id 'update-signup'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*Nothing was changed.'
        @(Get-Service -Name DiagTrack -ErrorAction SilentlyContinue | ForEach-Object { "$($_.StartType) $($_.Status)" }) | Should -Be $was
        $global:Eu.Writes.Count | Should -Be 0
    }

    It 'turns the flicker fix on, and takes it off again' {
        $path = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'
        (Invoke-EuRepair -Id 'fix-flicker').Status | Should -Be 'done'
        (Get-EuRegistryValue -Path $path -Name 'OverlayTestMode').Value | Should -Be 5
        (Invoke-EuRepair -Id 'flicker-undo').Status | Should -Be 'done'
        (Get-EuRegistryValue -Path $path -Name 'OverlayTestMode').Exists | Should -BeFalse
        (Invoke-EuRepair -Id 'flicker-undo').Status | Should -Be 'skipped'
    }

    # Twice off, because the second time the lock is already there.
    It 'turns Windows Update off with the lock, and back on without a trace of it' {
        function Get-Right([string]$Path) {
            $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, 'ReadSubTree', 'ReadPermissions, ReadKey')
            "$Path $($key.GetAccessControl('Access, Owner').GetSecurityDescriptorSddlForm('Access, Owner'))"
            foreach ($name in $key.GetSubKeyNames()) { Get-Right "$Path\$name" }
        }
        $services = 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc'
        $null = Invoke-EuRepair -Id 'update-on'
        $before = @(foreach ($n in $services) { Get-Right "SYSTEM\CurrentControlSet\Services\$n" })
        foreach ($i in 1, 2) {
            $off = Invoke-EuTweak -Id 'windows-update' -Way Apply
            $off.Status | Should -Be 'done' -Because $off.Detail
        }
        $locked = @(Get-EuLockedService)
        Add-Content -LiteralPath $env:EZUTIL_NOTES -Value "Windows Update off. Locked: $($locked -join ', '). $($off.Detail)"
        if ($locked.Count) { { Set-Service -Name wuauserv -StartupType Manual -ErrorAction Stop } | Should -Throw }
        $result = Invoke-EuRepair -Id 'update-on'
        $result.Status | Should -Be 'done' -Because $result.Detail
        @(Test-EuTweak -Id 'windows-update' -Way Default).Count | Should -Be 0
        @(Get-EuLockedService) | Should -BeNullOrEmpty
        @(foreach ($n in $services) { Get-Right "SYSTEM\CurrentControlSet\Services\$n" }) | Should -Be $before
        @(Get-ChildItem -LiteralPath "$env:SystemRoot\Temp" -Filter 'EZUtil-*' -Force) | Should -BeNullOrEmpty
    }
}
