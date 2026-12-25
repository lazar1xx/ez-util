# The parts in src/windows, with made-up machines. Nothing here changes Windows.

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/ez-util.lib.ps1')

    # On Linux these commands do not exist, so Pester needs something to replace.
    foreach ($name in 'Get-AppxPackage', 'Get-AppxProvisionedPackage', 'Remove-AppxPackage', 'Remove-AppxProvisionedPackage', 'Add-AppxPackage') {
        if (-not (Get-Command -Name $name -ErrorAction SilentlyContinue)) {
            Set-Item -Path "function:global:$name" -Value { param($Name, $PackageTypeFilter, $Package, $PackageName, $MainPackage, [switch]$AllUsers, [switch]$Online, [switch]$RegisterByFamilyName) }
        }
    }
    function New-TestFolder {
        # The temp variable on Windows can be a short (8.3) path, so it is not used there.
        $temp = [IO.Path]::GetTempPath()
        if ($env:LOCALAPPDATA) { $temp = Join-Path $env:LOCALAPPDATA 'Temp' }
        $path = Join-Path $temp ('ezutiltest-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $path | Out-Null
        $path
    }
    function New-TestFile([string]$Path, [string]$Text) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force | Out-Null
        [IO.File]::WriteAllText($Path, $Text)
    }
}

AfterAll {
    Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Preview records every change and reads nothing' {
    BeforeEach {
        Initialize-Eu -Preview
        $global:Eu.Restore = 'declined'
        Mock Get-AppxPackage { throw 'read in preview' }
        Mock Get-AppxProvisionedPackage { throw 'read in preview' }
        Mock Get-EuRegistryValue { throw 'read in preview' }
        Mock Test-Path { throw 'read in preview' }
    }

    It 'removes <_> only on paper' -ForEach 'Clipchamp', 'Copilot', 'Teams (personal)', 'PC maker apps' {
        $result = @(Remove-EuApp -Name $_)
        $result.Count | Should -Be 1
        $result[0].Status | Should -Be 'done'
        $global:Eu.Writes.Count | Should -BeGreaterThan 0
    }

    It 'previews Edge, OneDrive and the update service' {
        (Remove-EuEdge -Browser Brave).Status | Should -Be 'done'
        (Remove-EuOneDrive).Status | Should -Be 'done'
        (Repair-EuUpdateDefault).Status | Should -Be 'done'
        @($global:Eu.Writes | Where-Object { $_.Kind -eq 'uninstall' })[0].Target | Should -Not -Match 'delete-profile'
    }

    It 'previews the cleanup <_>' -ForEach 'temp-files', 'recycle-bin', 'old-updates', 'system-files' {
        (Invoke-EuCleanup -Id $_).Status | Should -Be 'done'
        $global:Eu.Writes.Count | Should -BeGreaterThan 0
    }

    It 'previews the repair <_>' -ForEach 'repair-windows', 'reset-update', 'reset-network', 'repair-installs', 'fix-flicker', 'virus-scan', 'update-on', 'edge-back', 'onedrive-back', 'copilot-back', 'flicker-undo' {
        $result = @(Invoke-EuRepair -Id $_)
        $result.Count | Should -Be 1
        $result[0].Status | Should -Be 'done'
        $result[0].Group | Should -Be 'fix'
        $global:Eu.Writes.Count | Should -BeGreaterThan 0
    }

    It 'says so when there is no flicker fix to undo' {
        $global:Eu.Preview = $false
        Mock Get-EuRegistryValue { New-Object psobject -Property @{ Exists = $false; Value = $null } }
        Mock Remove-EuRegistryValue { throw 'changed' }
        (Invoke-EuRepair -Id 'flicker-undo').Status | Should -Be 'skipped'
    }

    It 'never adds ResetBase and never cleans Downloads or the Recycle Bin' {
        $null = Invoke-EuCleanup -Id 'old-updates'
        $null = Invoke-EuCleanup -Id 'system-files'
        $all = ($global:Eu.Writes | ForEach-Object { $_.Target }) -join "`n"
        $all | Should -Not -Match 'ResetBase|Downloads|Recycle Bin|Defender|Windows\.old|cleanmgr'
    }
}

Describe 'Removing Store apps' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:gone = $false
        Mock Get-AppxProvisionedPackage { }
        Mock Remove-AppxPackage { $script:gone = $true }
    }

    It 'skips an app that is not there' {
        Mock Get-AppxPackage { }
        $result = @(Remove-EuApp -Name 'Netflix')
        $result[0].Status | Should -Be 'skipped'
        $global:Eu.Writes.Count | Should -Be 0
    }

    It 'gives one result for several packages' {
        Mock Get-AppxPackage {
            if ($script:gone -or $PackageTypeFilter -eq 'Bundle') { return }
            foreach ($name in 'Microsoft.BingNews', 'Microsoft.BingWeather') {
                [pscustomobject]@{ Name = $name; PackageFullName = "${name}_1"; NonRemovable = $false; IsFramework = $false; PackageUserInformation = @() }
            }
        }
        $result = @(Remove-EuApp -Name 'News, Weather and Bing')
        $result.Count | Should -Be 1
        $result[0].Status | Should -Be 'done'
    }

    It 'leaves a package Windows marks as not removable' {
        Mock Get-AppxPackage {
            if ($PackageTypeFilter -eq 'Main') { [pscustomobject]@{ Name = 'Microsoft.GamingApp'; PackageFullName = 'x'; NonRemovable = $true; IsFramework = $false } }
        }
        (Remove-EuApp -Name 'Xbox app').Status | Should -Be 'skipped'
        Should -Invoke Remove-AppxPackage -Times 0
    }

    It 'says failed when the app is still there' {
        Mock Get-AppxPackage {
            if ($PackageTypeFilter -eq 'Main') { [pscustomobject]@{ Name = 'Clipchamp.Clipchamp'; PackageFullName = 'x'; NonRemovable = $false; IsFramework = $false; PackageUserInformation = @() } }
        }
        Mock Remove-AppxPackage { throw 'no' }
        (Remove-EuApp -Name 'Clipchamp').Status | Should -Be 'failed'
    }

    It 'never removes <_>' -ForEach 'Microsoft.WindowsStore', 'Microsoft.XboxGamingOverlay', 'Microsoft.GamingServices', 'Microsoft.Win32WebViewHost', 'Microsoft.SecHealthUI', 'Microsoft.DesktopAppInstaller' {
        Test-EuNeverRemove $_ | Should -BeTrue
    }
}

Describe 'Edge is left alone when no browser can be installed' {
    It 'changes nothing' {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        Mock Get-EuEdgeExe { 'msedge.exe' }
        Mock Get-EuEdgeSetup { 'setup.exe' }
        Mock Get-EuBrowserPath { }
        Mock Install-EuApp { New-EuResult -Name 'Chrome' -Status failed -Group install }
        $result = Remove-EuEdge -Browser Chrome
        $result.Name | Should -Be 'Edge was left alone'
        $result.Status | Should -Be 'failed'
        $global:Eu.Writes.Count | Should -Be 0
    }

    It 'skips a PC without Edge' {
        Initialize-Eu
        Mock Get-EuEdgeExe { }
        (Remove-EuEdge -Browser Chrome).Status | Should -Be 'skipped'
    }
}

Describe 'When Windows guards the folder of the old Edge' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        Mock Get-EuRegistryValue { New-Object psobject -Property @{ Exists = $false; Value = $null } }
        Mock Set-EuRegistryValue { }
        Mock Remove-EuRegistryValue { }
        Mock Remove-Item { throw 'nothing of Windows may be deleted' }
        # The key and the folder are there, the file is not, and it can't be made.
        Mock Test-Path { $LiteralPath -notlike '*MicrosoftEdge.exe' }
        Mock New-Item { throw 'Access to the path is denied.' }
    }

    It 'goes on without the file, and takes back only its own value' {
        $made = @{}
        { Enable-EuEdgeRemoval -Made $made } | Should -Not -Throw
        Should -Invoke New-Item -Times 1 -Exactly
        $made.MadeFile | Should -BeNullOrEmpty
        $made.MadeFolder | Should -BeNullOrEmpty
        { Disable-EuEdgeRemoval -Made $made } | Should -Not -Throw
        Should -Invoke Remove-Item -Times 0 -Exactly
        Should -Invoke Remove-EuRegistryValue -Times 1 -Exactly -ParameterFilter { $Name -eq 'AllowUninstall' }
    }
}

Describe 'Windows Update Blocker' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:base = New-TestFolder
        # A stand-in for the real program, in a zip like the one from its makers.
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        New-TestFile (Join-Path $script:base (Join-Path 'in' (Join-Path 'Wub' 'Wub_x64.exe'))) 'the program'
        $script:zip = Join-Path $script:base 'good.zip'
        [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $script:base 'in'), $script:zip)
        $script:exe = Join-Path $script:base (Join-Path 'in' (Join-Path 'Wub' 'Wub_x64.exe'))
        $script:info = @{ Url = 'https://example.invalid/'; File = 'Wub_x64.exe'; Size = (Get-Item $script:exe).Length; Hash = (Get-FileHash $script:exe).Hash }
        Mock Get-EuBlockerInfo { $script:info }
        $script:work = Join-Path $script:base 'work'
        Mock New-EuGuardedFolder { (New-Item -ItemType Directory -Path $script:work).FullName }
        Mock Invoke-WebRequest { Copy-Item -LiteralPath $script:zip -Destination $OutFile }
        Mock Invoke-EuTool { }
        Mock Get-EuLockedService { 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc' }
        Mock Repair-EuLock { }
        Mock Test-EuUsualRight { $true }
        Mock Unlock-EuUpdateService { }
    }
    AfterEach { Remove-Item -LiteralPath $script:base -Recurse -Force }

    It 'does not say it locked when there is no lock' {
        Mock Get-EuLockedService { 'BITS' }
        Invoke-EuUpdateBlocker | Should -Be 'it did not lock every service'
        Should -Invoke Unlock-EuUpdateService -Times 1 -Exactly
    }

    It 'never leaves half a lock when the tool is stopped' {
        Mock Invoke-EuTool { throw 'it took too long' }
        Invoke-EuUpdateBlocker | Should -Be 'it took too long'
        Should -Invoke Unlock-EuUpdateService -Times 1 -Exactly
    }

    It 'locks nothing when a service has rights of its own' {
        Mock Test-EuUsualRight { $Service -ne 'BITS' }
        Invoke-EuUpdateBlocker | Should -BeLike 'this version of Windows guards*'
        Should -Invoke Invoke-EuTool -Times 0 -Exactly
        Should -Invoke Unlock-EuUpdateService -Times 0 -Exactly
    }

    It 'locks only the services this app turns off itself' {
        $lines = @((Get-EuBlockerSetting) -split "`r?`n" | Where-Object { $_ -match '=\d,\d' })
        ($lines -replace '=.*' | Sort-Object) -join ' ' | Should -Be 'BITS UsoSvc WaaSMedicSvc wuauserv'
        Get-EuBlockerSetting | Should -Not -Match 'Block_Process_List|TrustedInstaller|DoSvc|InstallService'
    }

    It 'starts only the version that was tested, and leaves nothing behind' {
        Invoke-EuUpdateBlocker | Should -BeNullOrEmpty
        Should -Invoke Invoke-EuTool -Times 1 -Exactly -ParameterFilter { $File -like '*Wub_x64.exe' -and "$Arguments" -eq '/D /P' }
        Test-Path $script:work | Should -BeFalse
    }

    It 'never starts another version' {
        $script:info.Hash = '0' * 64
        Invoke-EuUpdateBlocker | Should -BeLike '*not the version this app knows*'
        Should -Invoke Invoke-EuTool -Times 0 -Exactly
        Test-Path $script:work | Should -BeFalse
    }

    It 'says so when the website gives a page instead of the file' {
        Mock Invoke-WebRequest { [IO.File]::WriteAllText($OutFile, '<html>One moment, please...</html>') }
        Invoke-EuUpdateBlocker | Should -Be 'its website did not give the file'
        Mock Invoke-WebRequest { throw 'no network' }
        Invoke-EuUpdateBlocker | Should -Be 'its website could not be reached'
        Should -Invoke Invoke-EuTool -Times 0 -Exactly
    }

    It 'downloads nothing in a preview' {
        $global:Eu.Preview = $true
        Invoke-EuUpdateBlocker | Should -BeNullOrEmpty
        Should -Invoke Invoke-WebRequest -Times 0 -Exactly
    }
}

Describe 'Windows Update off and on, with the lock' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:order = New-Object System.Collections.Generic.List[string]
        Mock Invoke-EuRegistryAction { 'done' }
        Mock Invoke-EuServiceAction { $script:order.Add('service'); 'done' }
        Mock Test-EuServiceAction { }
        Mock Invoke-EuTaskAction { 'done' }
        Mock Unlock-EuUpdateService { $script:order.Add('unlock') }
        Mock Invoke-EuUpdateBlocker { $script:order.Add('lock') }
        Mock Repair-EuUpdateDefault { }
        Mock Get-EuBlockerLeftover { }
    }

    It 'takes an old lock off first, and locks last' {
        $result = Invoke-EuTweak -Id 'windows-update' -Way Apply
        $result.Status | Should -Be 'done'
        $result.Detail | Should -BeLike '*Windows Update Blocker by Sordum*'
        $script:order -join ' ' | Should -Be 'unlock service service service lock'
    }

    It 'still turns updates off when the lock cannot be added, and says so' {
        Mock Invoke-EuUpdateBlocker { 'its website did not give the file' }
        $result = Invoke-EuTweak -Id 'windows-update' -Way Apply
        $result.Status | Should -Be 'done'
        $result.Detail | Should -BeLike '*lock was not added: its website did not give the file. Another program can turn updates back on.'
    }

    It 'goes back without the tool' {
        (Invoke-EuTweak -Id 'windows-update' -Way Default).Status | Should -Be 'done'
        $script:order -join ' ' | Should -Be 'unlock service service service'
        Should -Invoke Invoke-EuUpdateBlocker -Times 0 -Exactly
    }

    It 'says so when the lock does not come off' {
        Mock Unlock-EuUpdateService { throw 'Windows did not allow taking the lock off.' }
        $result = Invoke-EuTweak -Id 'windows-update' -Way Default
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*the lock on Windows Update: Windows did not allow*'
    }

    It 'never runs the tool for another tweak' {
        $null = Invoke-EuTweak -Id 'game-mode' -Way Apply
        $script:order.Count | Should -Be 0
    }
}

Describe 'Being blocked by Windows or an antivirus' {
    It 'names <Who> for error <Code>' -ForEach @(
        @{ Code = 4551; Who = 'Smart App Control' }
        @{ Code = 1260; Who = 'A rule on this PC' }
        @{ Code = 225; Who = 'Your antivirus' }
        @{ Code = 226; Who = 'Your antivirus' }
    ) {
        $inner = New-Object ComponentModel.Win32Exception $Code
        Get-EuBlockText (New-Object System.Exception 'x', $inner) | Should -BeLike "$Who stopped this step*"
        Get-EuBlockText (New-Object IO.IOException 'x', ([int](-2147024896 + $Code))) | Should -BeLike "$Who stopped this step*"
    }
    It 'says nothing for other errors' {
        Get-EuBlockText (New-Object ComponentModel.Win32Exception 5) | Should -BeNullOrEmpty
        Get-EuBlockText (New-Object System.Exception 'x') | Should -BeNullOrEmpty
    }
    It 'puts it in the result' {
        Initialize-Eu
        function global:Invoke-EuTestBlock { throw (New-Object ComponentModel.Win32Exception 225) }
        try { $result = Invoke-EuWork -Work (New-EuWork -Name 'x' -Group fix -Call 'Invoke-EuTestBlock') }
        finally { Remove-Item function:global:Invoke-EuTestBlock }
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike 'Your antivirus stopped this step*'
    }
}

Describe 'The free update sign-up on Windows 10' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Windows = 10
        $global:Eu.Restore = 'declined'
        $script:state = 'Manual'
        $script:there = $true
        $script:code = 0
        Mock Get-EuService { New-Object psobject -Property @{ StartType = $script:state; Status = 'Running' } }
        Mock Test-Path { $script:there }
        Mock Invoke-EuServiceAction { 'done' }
        Mock Invoke-EuTool { New-Object psobject -Property @{ ExitCode = $script:code; Output = ''; TimedOut = $false } }
    }

    It 'does not call it done when the check of Windows fails, and says what did change' {
        $script:code = 5
        $result = Invoke-EuRepair -Id 'update-signup'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*The service it needs is on again*'
    }

    It 'turns the service back on, then lets Windows check the PC' {
        $result = Invoke-EuRepair -Id 'update-signup'
        $result.Status | Should -Be 'done'
        $result.Restart | Should -BeTrue
        Should -Invoke Invoke-EuServiceAction -Times 1 -Exactly -ParameterFilter { $Action.name -eq 'DiagTrack' -and $Way -eq 'Default' -and $Action.default.startup -eq 'Automatic' -and $Action.default.start }
        Should -Invoke Invoke-EuTool -Times 1 -Exactly -ParameterFilter { $File -like '*ClipESUConsumer.exe' -and "$Arguments" -eq '-evaluateEligibility' }
    }

    It 'changes nothing when <Why>' -ForEach @(
        @{ Why = 'Windows Update is off'; State = 'Disabled'; There = $true; Says = 'Windows Update is turned off*' }
        @{ Why = 'updates are missing'; State = 'Manual'; There = $false; Says = 'This PC is missing updates*' }
    ) {
        $script:state = $State
        $script:there = $There
        $result = Invoke-EuRepair -Id 'update-signup'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike $Says
        Should -Invoke Invoke-EuServiceAction -Times 0 -Exactly
        Should -Invoke Invoke-EuTool -Times 0 -Exactly
    }

    It 'only writes it down in preview' {
        $global:Eu.Preview = $true
        (Invoke-EuRepair -Id 'update-signup').Status | Should -Be 'done'
    }
}

Describe 'When Windows still has to restart to finish an update' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        Mock Get-EuSystemTool { $Name }
        # The real answer of DISM, 0x800F0806.
        Mock Wait-EuProcess {
            $code = 0
            if ($Info.FileName -eq 'Dism.exe') { $code = -2146498554 }
            New-Object psobject -Property @{ ExitCode = $code; Output = ''; TimedOut = $false }
        }
    }

    It 'asks for a restart instead of showing a number: <Call>' -ForEach @(
        @{ Call = 'Clear-EuOldUpdate' }
        @{ Call = 'Repair-EuWindowsFile' }
    ) {
        $result = & $Call -Name 'x'
        $result.Status | Should -Be 'failed'
        $result.Restart | Should -BeTrue
        $result.Detail | Should -Be 'Windows has to restart first, to finish an update. Restart the PC and run this again.'
    }
}

Describe 'Copying OneDrive files home' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:base = New-TestFolder
        $script:from = Join-Path $script:base 'OneDrive'
        $script:to = Join-Path $script:base 'Documents'
        New-TestFile (Join-Path $script:from 'a.txt') 'one'
        New-TestFile (Join-Path $script:from (Join-Path 'sub' 'b.txt')) 'two'
        $script:set = @([pscustomobject]@{ Leaf = 'Documents'; Source = $script:from; Target = $script:to })
    }
    AfterEach { Remove-Item -LiteralPath $script:base -Recurse -Force }

    It 'copies and keeps the originals' {
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'ok'
        Get-Content (Join-Path $script:to (Join-Path 'sub' 'b.txt')) | Should -Be 'two'
        Test-Path (Join-Path $script:from 'a.txt') | Should -BeTrue
    }

    It 'never writes over a different file' {
        New-TestFile (Join-Path $script:to 'a.txt') 'mine'
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'ok'
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'ok'
        Get-Content (Join-Path $script:to 'a.txt') | Should -Be 'mine'
        Get-Content (Join-Path $script:to 'a (from OneDrive).txt') | Should -Be 'one'
        Test-Path (Join-Path $script:to 'a (from OneDrive 2).txt') | Should -BeFalse
    }

    It 'copies nothing when a file is only online and cannot be downloaded' {
        Mock Test-EuOnlineOnly { $true }
        Mock Wait-EuOneDriveDownload { $false }
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'online'
        Test-Path $script:to | Should -BeFalse
        $global:Eu.Writes.Count | Should -Be 0
    }

    It 'copies files that were only online once they are downloaded' {
        Mock Test-EuOnlineOnly { $true }
        Mock Wait-EuOneDriveDownload { $true }
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'ok'
        Should -Invoke Wait-EuOneDriveDownload -Times 1 -Exactly -ParameterFilter { $Files.Count -eq 2 }
        Get-Content (Join-Path $script:to 'a.txt') | Should -Be 'one'
    }

    It 'does not wait for a download when OneDrive is not running' {
        Mock Get-Process { }
        Wait-EuOneDriveDownload -Files (Join-Path $script:from 'a.txt') | Should -BeFalse
        $global:Eu.Writes.Count | Should -Be 0
    }

    It 'asks for room for the download and the copy' {
        Mock Test-EuOnlineOnly { $true }
        Mock Wait-EuOneDriveDownload { $true }
        Mock Get-EuFreeSpace { [long]200MB + 5 }
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'space'
        Should -Invoke Wait-EuOneDriveDownload -Times 0 -Exactly
    }

    It 'knows the online-only marks' {
        foreach ($mark in 0x1000, 0x40000, 0x400000) { Test-EuOnlineOnly ($mark -bor 0x20) | Should -BeTrue }
        Test-EuOnlineOnly 0x80020 | Should -BeFalse
    }

    It 'stops when there is too little room' {
        Mock Get-EuFreeSpace { [long]10 }
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'space'
        Test-Path $script:to | Should -BeFalse
    }

    It 'reports a copy that fails' {
        New-TestFile (Join-Path $script:to 'sub') 'a file where a folder has to go'
        (Copy-EuFolderSet -Folders $script:set).Status | Should -Be 'failed'
    }

    It 'stops when a folder cannot be found, for example on a drive that is not plugged in' {
        $gone = [pscustomobject]@{ Leaf = 'Pictures'; Source = (Join-Path $script:base 'not-there'); Target = (Join-Path $script:base 'Pictures') }
        $result = Copy-EuFolderSet -Folders @($script:set[0], $gone)
        $result.Status | Should -Be 'failed'
        $result.Names | Should -Be 'Pictures'
        Test-Path $script:to | Should -BeFalse
    }

    It 'points the folders home only after a good copy' {
        Mock Get-EuRegistryValue {
            if ($Name -eq 'Personal') { return [pscustomobject]@{ Exists = $true; Value = (Join-Path $script:from 'sub') } }
            [pscustomobject]@{ Exists = $false; Value = $null }
        }
        Mock Set-EuRegistryValue { }
        $result = Copy-EuOneDriveFile -Root 'HKCU:\Software\EzUtilTest' -ProfilePath $script:base
        $result.Status | Should -Be 'ok'
        Should -Invoke Set-EuRegistryValue -Times 1 -ParameterFilter { $Name -eq 'Personal' -and $Value -eq '%USERPROFILE%\Documents' -and $ValueKind -eq 'ExpandString' }
        # Everything outside the normal folders goes into one folder in Documents, and nothing is copied twice.
        $rest = Join-Path $script:to 'From OneDrive'
        $result.Rest | Should -Be $rest
        Get-Content (Join-Path $rest 'a.txt') | Should -Be 'one'
        Test-Path (Join-Path $rest 'sub') | Should -BeFalse
        Get-Content (Join-Path $script:to 'b.txt') | Should -Be 'two'
    }
}

Describe 'Emptying the old OneDrive folder' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:base = New-TestFolder
        $script:from = Join-Path $script:base 'OneDrive'
        $script:to = Join-Path $script:base 'Documents'
        New-TestFile (Join-Path $script:from 'a.txt') 'one'
        New-TestFile (Join-Path $script:from (Join-Path 'sub' 'b.txt')) 'two'
        New-TestFile (Join-Path $script:from (Join-Path 'sub' 'desktop.ini')) 'looks'
        New-TestFile (Join-Path $script:from (Join-Path (Join-Path 'sub' 'deeper') (Join-Path 'still' 'c.txt'))) 'three'
        $script:copies = (Copy-EuFolderSet -Folders ([pscustomobject]@{ Leaf = 'OneDrive'; Source = $script:from; Target = $script:to; Rest = $true; Skip = @() })).Copies
    }
    AfterEach { Remove-Item -LiteralPath $script:base -Recurse -Force }

    It 'deletes the originals and the folder when every copy is the same' {
        Clear-EuOneDriveFolder -Copies $script:copies -Folders $script:from | Should -BeNullOrEmpty
        Test-Path $script:from | Should -BeFalse
        Get-Content (Join-Path $script:to (Join-Path 'sub' 'b.txt')) | Should -Be 'two'
    }

    It 'keeps an original that was changed after it was copied' {
        [IO.File]::WriteAllText((Join-Path $script:from 'a.txt'), 'new')
        Clear-EuOneDriveFolder -Copies $script:copies -Folders $script:from | Should -Be $script:from
        [IO.File]::ReadAllText((Join-Path $script:from 'a.txt')) | Should -Be 'new'
    }

    It 'keeps an original whose copy is gone' {
        Remove-Item (Join-Path $script:to 'a.txt')
        Clear-EuOneDriveFolder -Copies $script:copies -Folders $script:from | Should -Be $script:from
        Test-Path (Join-Path $script:from 'a.txt') | Should -BeTrue
    }

    It 'keeps a file that appeared after the copying' {
        New-TestFile (Join-Path $script:from (Join-Path 'sub' 'late.txt')) 'late'
        Clear-EuOneDriveFolder -Copies $script:copies -Folders $script:from | Should -Be $script:from
        Get-Content (Join-Path $script:from (Join-Path 'sub' 'late.txt')) | Should -Be 'late'
        Test-Path (Join-Path $script:from 'a.txt') | Should -BeFalse
    }

    It 'never deletes outside the OneDrive folder' {
        $other = Join-Path $script:base 'other.txt'
        New-TestFile $other 'x'
        New-TestFile (Join-Path $script:to 'other.txt') 'x'
        $wrong = [pscustomobject]@{ From = $other; To = (Join-Path $script:to 'other.txt') }
        $null = Clear-EuOneDriveFolder -Copies $wrong -Folders $script:from
        Test-Path $other | Should -BeTrue
    }

    It 'deletes nothing in a preview' {
        $global:Eu.Preview = $true
        $null = Clear-EuOneDriveFolder -Copies $script:copies -Folders $script:from
        Test-Path (Join-Path $script:from 'a.txt') | Should -BeTrue
    }

    It 'knows an empty OneDrive folder' {
        Test-EuHasFile -Path $script:from | Should -BeTrue
        foreach ($copy in $script:copies) { Remove-Item -LiteralPath $copy.From }
        Test-EuHasFile -Path $script:from | Should -BeFalse
    }

    It 'stops when a folder on either side is a link, because the copy could be the original' {
        $kind = 'SymbolicLink'
        if ([Environment]::OSVersion.Platform -eq 'Win32NT') { $kind = 'Junction' }
        # Documents\sub leads into OneDrive.
        $second = Join-Path $script:base 'Second'
        New-Item -ItemType Directory -Path $second | Out-Null
        New-Item -ItemType $kind -Path (Join-Path $second 'sub') -Target (Join-Path $script:from 'sub') | Out-Null
        $result = Copy-EuFolderSet -Folders ([pscustomobject]@{ Leaf = 'Documents'; Source = $script:from; Target = $second; Rest = $false; Skip = @() })
        $result.Status | Should -Be 'link'
        $result.Copies.Count | Should -Be 0
        # The folder in OneDrive is itself a link home.
        New-Item -ItemType $kind -Path (Join-Path $script:from 'Documents') -Target $script:to | Out-Null
        (Copy-EuFolderSet -Folders ([pscustomobject]@{ Leaf = 'Documents'; Source = (Join-Path $script:from 'Documents'); Target = $script:to; Rest = $false; Skip = @() })).Status | Should -Be 'link'
        Get-Content (Join-Path $script:from (Join-Path 'sub' 'b.txt')) | Should -Be 'two'
        Get-Content (Join-Path $script:to 'a.txt') | Should -Be 'one'
        foreach ($link in (Join-Path $second 'sub'), (Join-Path $script:from 'Documents')) { [IO.Directory]::Delete($link) }
    }

    It 'stops when a copy has the right size but not the same contents' {
        $new = Join-Path $script:base 'New'
        Mock Test-EuSameFile { $false }
        $result = Copy-EuFolderSet -Folders ([pscustomobject]@{ Leaf = 'OneDrive'; Source = $script:from; Target = $new; Rest = $true; Skip = @() })
        $result.Status | Should -Be 'failed'
        Test-Path (Join-Path $script:from 'a.txt') | Should -BeTrue
    }

    It 'does not call a folder empty when its drive is not there, or when it is a whole drive' {
        Mock Get-EuOneDriveExe { 'x' }
        Mock Get-EuUser { [pscustomobject]@{ Root = 'HKCU:'; Profile = $script:base; Same = $true } }
        Mock Get-EuOneDriveFolder { $script:set }
        Mock Test-Path { $false } -ParameterFilter { $LiteralPath -eq [IO.Path]::GetPathRoot($script:from) }
        $script:set = $script:from
        Get-EuOneDriveProblem -Root 'HKCU:' -ProfilePath $script:base | Should -BeLike '*that drive cannot be opened now*'
        Get-EuOneDriveState | Should -Be 'files'
        $script:set = 'D:'
        Get-EuOneDriveProblem -Root 'HKCU:' -ProfilePath $script:base | Should -BeLike '*holds more than OneDrive*'
        $script:set = $script:base
        Get-EuOneDriveProblem -Root 'HKCU:' -ProfilePath $script:base | Should -BeLike '*holds more than OneDrive*'
    }

    It 'says "files" when it cannot look' {
        Mock Get-EuOneDriveExe { 'x' }
        Mock Get-EuUser { throw 'no' }
        Get-EuOneDriveState | Should -Be 'files'
    }
}

Describe 'Removing OneDrive' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $script:same = $true
        Mock Get-EuUser { [pscustomobject]@{ Same = $script:same; Root = 'HKCU:\Software\EzUtilTest'; Profile = 'x'; LocalAppData = 'x' } }
        Mock Get-EuOneDriveFolder { }
        Mock Get-EuOneDriveExe { if (-not $script:removed) { 'OneDrive.exe' } }
        Mock Get-EuOneDriveUninstaller { [pscustomobject]@{ File = 'OneDriveSetup.exe'; Arguments = @() } }
        Mock Test-EuMicrosoftFile { $true }
        Mock Get-Process { }
        Mock Invoke-EuOneDriveUninstall { $script:removed = $true }
        Mock Clear-EuOneDriveRest { }
        $script:removed = $false
        $script:folders = [string[]]@('Desktop', 'Documents')
        Mock Copy-EuOneDriveFile { [pscustomobject]@{ Status = 'ok'; Names = @(); Links = 0; Folders = $script:folders } }
    }

    It 'stops before copying when the app runs as another person' {
        $script:same = $false
        $result = Remove-EuOneDrive
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*Nothing was changed.'
        Should -Invoke Copy-EuOneDriveFile -Times 0 -Exactly
        Should -Invoke Invoke-EuOneDriveUninstall -Times 0 -Exactly
    }

    It 'never runs an uninstaller that is not from Microsoft' {
        Mock Test-EuMicrosoftFile { $false }
        (Remove-EuOneDrive).Status | Should -Be 'failed'
        Should -Invoke Copy-EuOneDriveFile -Times 0 -Exactly
        Should -Invoke Invoke-EuOneDriveUninstall -Times 0 -Exactly
    }

    It 'says when some of its own files are in use' {
        Mock Clear-EuOneDriveRest { 'C:\some\OneDrive' }
        $result = Remove-EuOneDrive
        $result.Status | Should -Be 'done'
        $result.Detail | Should -BeLike '*After a restart you can delete C:\some\OneDrive.'
    }

    It 'says where the files are now' {
        $result = Remove-EuOneDrive
        $result.Status | Should -Be 'done'
        $result.Detail | Should -BeLike 'Your files are now in Desktop, Documents. What is at onedrive.com stays there.*'
    }

    It 'empties the folder only after OneDrive is gone' {
        Mock Clear-EuOneDriveFolder { if (-not $script:removed) { throw 'too early' } }
        (Remove-EuOneDrive).Status | Should -Be 'done'
        Should -Invoke Clear-EuOneDriveFolder -Times 1 -Exactly
        Mock Invoke-EuOneDriveUninstall { }
        $script:removed = $false
        (Remove-EuOneDrive).Status | Should -Be 'failed'
        Should -Invoke Clear-EuOneDriveFolder -Times 1 -Exactly
    }

    It 'deletes nothing while Windows still uses a folder in there' {
        Mock Get-EuFolderStillUsed { 'Favorites' }
        Mock Clear-EuOneDriveFolder { }
        (Remove-EuOneDrive).Status | Should -Be 'done'
        Should -Invoke Clear-EuOneDriveFolder -Times 0 -Exactly
    }

    It 'does not say files were moved when there were none' {
        $script:folders = [string[]]@()
        (Remove-EuOneDrive).Detail | Should -Be 'There were no files in it.'
    }
}

Describe 'Clearing a folder' {
    It 'keeps out of links and leaves newer files' {
        Initialize-Eu
        $base = New-TestFolder
        $temp = Join-Path $base 'Temp'
        New-TestFile (Join-Path $temp (Join-Path 'deep' 'old.txt')) ('x' * 100)
        New-TestFile (Join-Path $base (Join-Path 'Downloads' 'keep.txt')) 'keep'
        $type = 'SymbolicLink'
        if ([Environment]::OSVersion.Platform -eq 'Win32NT') { $type = 'Junction' }
        New-Item -ItemType $type -Path (Join-Path $temp 'link') -Value (Join-Path $base 'Downloads') | Out-Null

        Clear-EuFolder -Path $temp -Before (Get-Date).AddDays(-1) | Should -Be 0
        Test-Path (Join-Path $temp (Join-Path 'deep' 'old.txt')) | Should -BeTrue
        Clear-EuFolder -Path $temp | Should -Be 100
        Test-Path (Join-Path $temp 'deep') | Should -BeFalse
        Test-Path (Join-Path $base (Join-Path 'Downloads' 'keep.txt')) | Should -BeTrue

        [IO.Directory]::Delete((Join-Path $temp 'link'))
        Remove-Item -LiteralPath $base -Recurse -Force
    }

    It 'takes only the files it was asked for, and leaves the folders' {
        Initialize-Eu
        $base = New-TestFolder
        New-TestFile (Join-Path $base (Join-Path 'deep' 'crash.dmp')) ('x' * 50)
        New-TestFile (Join-Path $base (Join-Path 'deep' 'notes.txt')) 'keep'
        Clear-EuFolder -Path $base -Only '*.dmp' | Should -Be 50
        Test-Path (Join-Path $base (Join-Path 'deep' 'crash.dmp')) | Should -BeFalse
        Test-Path (Join-Path $base (Join-Path 'deep' 'notes.txt')) | Should -BeTrue
        Remove-Item -LiteralPath $base -Recurse -Force
    }
}

Describe 'WinGet and slow tools' {
    BeforeEach {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
    }

    It 'reads exit code <code> as <status>' -ForEach @(
        @{ code = 0; status = 'done' }, @{ code = -1978335189; status = 'skipped' }, @{ code = -1978335135; status = 'skipped' },
        @{ code = -1978334963; status = 'skipped' }, @{ code = -1978334967; status = 'done' }, @{ code = -1978335224; status = 'failed' }, @{ code = 1; status = 'failed' }) {
        (Get-EuWingetOutcome -ExitCode $code).Status | Should -Be $status
    }

    It 'passes the agreed flags' {
        Mock Get-EuWinget { 'winget.exe' }
        Mock Invoke-EuTool { [pscustomobject]@{ ExitCode = 0; TimedOut = $false } }
        (Install-EuApp -Name 'Steam').Status | Should -Be 'done'
        Should -Invoke Invoke-EuTool -ParameterFilter {
            ($Arguments -join ' ') -eq 'install --id Valve.Steam -e --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity'
        }
    }

    It 'tells the person when an app may have gone to another account' {
        Mock Get-EuWinget { 'winget.exe' }
        Mock Invoke-EuTool { New-Object psobject -Property @{ ExitCode = 0; TimedOut = $false; Output = ''; Lines = @() } }
        Mock Get-EuUser { New-Object psobject -Property @{ Same = $false } }
        $result = Install-EuApp -Name 'Discord' -Id 'Discord.Discord'
        $result.Detail | Should -BeLike '*administrator*'
        # It must also reach the last screen.
        $global:Eu.Job = @{ Results = @($result) }
        $global:EuUi = @{ Run = @{ Kind = 'install' } }
        @(Get-EuOutcomes | Where-Object { $_.Text -like '*administrator*' }).Count | Should -Be 1
        Remove-Variable EuUi -Scope Global
    }

    It 'says what to do when WinGet is missing' {
        Mock Get-EuWinget { }
        $result = Install-EuApp -Name 'Steam'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -Match 'Repair app installs'
    }

    It 'returns the exit code and output of a tool' {
        $shell = (Get-Process -Id $PID).Path
        $run = Invoke-EuTool -File $shell -Arguments '-NoProfile', '-Command', 'Write-Output hello; exit 3' -Ok 3
        $run.ExitCode | Should -Be 3
        $run.Output | Should -Match 'hello'
        { Invoke-EuTool -File $shell -Arguments '-NoProfile', '-Command', 'exit 4' } | Should -Throw '*exit code 4*'
    }

    It 'stops a tool that takes too long' {
        $run = Invoke-EuTool -File (Get-Process -Id $PID).Path -Arguments '-NoProfile', '-Command', 'Start-Sleep 60' -TimeoutSec 2 -AnyExit
        $run.TimedOut | Should -BeTrue
    }
}
