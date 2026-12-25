# The engine: writing, the signed-in user, every action type, and the round trip on Windows.

BeforeDiscovery {
    $script:canChange = $env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT'
    $script:tweakIds = @((Get-Content (Join-Path $PSScriptRoot '../config/tweaks.json') -Raw | ConvertFrom-Json).tweaks |
            ForEach-Object { @{ Id = $_.id; Windows = $_.windows } })
}

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    . (Join-Path $root 'dist/ez-util.lib.ps1')

    # Commands that exist only on Windows get an empty stand-in, so they can be mocked elsewhere.
    $stubs = @{
        'Get-Service'                      = 'param($Name)'
        'Set-Service'                      = 'param($Name, $StartupType)'
        'Stop-Service'                     = 'param($Name, [switch]$Force)'
        'Start-Service'                    = 'param($Name)'
        'Get-ScheduledTask'                = 'param($TaskPath)'
        'Disable-ScheduledTask'            = 'param($TaskName, $TaskPath)'
        'Enable-ScheduledTask'             = 'param($TaskName, $TaskPath)'
        'Get-NetAdapter'                   = 'param([switch]$Physical)'
        'Get-NetAdapterAdvancedProperty'   = 'param($Name, $RegistryKeyword)'
        'Get-NetIPInterface'               = 'param($InterfaceIndex, $AddressFamily)'
        'Get-DnsClientServerAddress'       = 'param($InterfaceIndex, $AddressFamily)'
        'Set-DnsClientServerAddress'       = 'param($InterfaceIndex, $ServerAddresses, [switch]$ResetServerAddresses)'
        'Set-NetAdapterAdvancedProperty'   = 'param($Name, $RegistryKeyword, $RegistryValue)'
        'Reset-NetAdapterAdvancedProperty' = 'param($Name, $DisplayName)'
    }
    foreach ($name in $stubs.Keys) {
        if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
            Set-Item -Path "function:$name" -Value ([scriptblock]::Create($stubs[$name]))
        }
    }

    function Use-TestState {
        param([switch]$Preview, [string]$Restore = 'declined')
        Initialize-Eu -Preview:$Preview
        $global:Eu.Restore = $Restore
        $global:Eu.User = New-Object psobject -Property @{ Sid = 'S-1-5-21-1'; Root = 'HKCU:'; Profile = 'C:\Users\a'; LocalAppData = 'C:\Users\a\AppData\Local'; Same = $true }
    }
}

AfterAll { Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue }

Describe 'The build script' {
    BeforeAll {
        function New-BuildCopy {
            $copy = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path (Join-Path $copy 'config') | Out-Null
            Copy-Item (Join-Path $root 'build.ps1') $copy
            Copy-Item (Join-Path $root 'config/tweaks.json') (Join-Path $copy 'config')
            $copy
        }
    }

    It 'works with no src folder, and has no download address without a tag' {
        $copy = New-BuildCopy
        & (Join-Path $copy 'build.ps1')
        . (Join-Path $copy 'dist/ez-util.lib.ps1')
        (Get-EuBuildInfo).Url | Should -Be ''
    }

    It 'writes the release address for a tag' {
        $copy = New-BuildCopy
        & (Join-Path $copy 'build.ps1') -Tag 'v0.1.0-preview'
        . (Join-Path $copy 'dist/ez-util.lib.ps1')
        (Get-EuBuildInfo).Url | Should -Be 'https://github.com/lazar1xx/ez-util/releases/download/v0.1.0-preview/ez-util.ps1'
    }

    It 'refuses a tag that could break the script' {
        $copy = New-BuildCopy
        { & (Join-Path $copy 'build.ps1') -Tag "v1'; calc" } | Should -Throw
    }

    It 'refuses a line that would end the embedded text early' {
        $copy = New-BuildCopy
        New-Item -ItemType Directory -Path (Join-Path $copy 'src/ui') | Out-Null
        Set-Content (Join-Path $copy 'src/ui/Bad.xaml') "<a>`n'@`n</a>"
        { & (Join-Path $copy 'build.ps1') } | Should -Throw
    }

    It 'carries the license texts, because people get only this file' {
        $text = [IO.File]::ReadAllText((Join-Path $root 'dist/ez-util.ps1'))
        $text | Should -Match '(?m)^# MIT License$'
        $text | Should -Match '(?m)^# SIL OPEN FONT LICENSE Version 1\.1'
        $text | Should -Match '(?m)^# Copyright 2021 The Albert Sans Project Authors'
        $start = "`nStart-EzUtil`n"
        $text.Substring($text.LastIndexOf($start) + $start.Length) | Should -Not -Match '(?m)^[^#\r\n]'
    }

    It 'embeds the data so it reads back' {
        Use-TestState
        @((Get-EuData 'tweaks').tweaks).Count | Should -BeGreaterThan 10
    }
}

Describe 'Windows 10 and 11 each get their own list' {
    BeforeAll { Use-TestState }

    It 'knows which one it runs on' {
        $build = [Environment]::OSVersion.Version.Build
        $wanted = 11
        if ([Environment]::OSVersion.Platform -eq 'Win32NT' -and $build -lt 22000) { $wanted = 10 }
        $global:Eu.Windows | Should -Be $wanted
    }

    It 'starts on build <Build>: <Runs>' -ForEach @(
        @{ Build = 17763; Runs = $false }
        @{ Build = 19041; Runs = $true }
        @{ Build = 19045; Runs = $true }
        @{ Build = 22000; Runs = $true }
        @{ Build = 26200; Runs = $true }
    ) {
        Test-EuCanRun $Build | Should -Be $Runs
    }

    It 'shows <Item> only on Windows <Windows>' -ForEach @(
        @{ Data = 'tweaks'; Part = 'tweaks'; Item = 'Windowed-game boost'; Windows = 11 }
        @{ Data = 'tweaks'; Part = 'tweaks'; Item = 'Recall'; Windows = 11 }
        @{ Data = 'tweaks'; Part = 'tweaks'; Item = 'Memory Integrity'; Windows = 11 }
        @{ Data = 'debloat'; Part = 'commonJunk'; Item = 'Widgets'; Windows = 11 }
        @{ Data = 'debloat'; Part = 'commonJunk'; Item = 'Cortana'; Windows = 10 }
        @{ Data = 'debloat'; Part = 'usefulToSome'; Item = 'Mixed Reality Portal'; Windows = 10 }
        @{ Data = 'debloat'; Part = 'usefulToSome'; Item = 'Movies & TV'; Windows = 10 }
        @{ Data = 'tweaks'; Part = 'tweaks'; Item = 'Delay big updates'; Windows = 11 }
        @{ Data = 'debloat'; Part = 'usefulToSome'; Item = 'Paint'; Windows = 11 }
        @{ Data = 'debloat'; Part = 'usefulToSome'; Item = 'Paint 3D'; Windows = 10 }
        @{ Data = 'repairs'; Part = 'repairs'; Item = 'Free update sign-up'; Windows = 10 }
        @{ Data = 'content'; Part = 'Start'; Item = 'Security updates'; Windows = 10 }
        @{ Data = 'content'; Part = 'Guides'; Item = 'Move to Windows 11'; Windows = 10 }
        @{ Data = 'content'; Part = 'Guides'; Item = 'News on the taskbar'; Windows = 10 }
    ) {
        foreach ($version in 10, 11) {
            $global:Eu.Windows = $version
            (@((Get-EuData $Data).$Part).name -contains $Item) | Should -Be ($version -eq $Windows)
        }
    }

    It 'keeps everything that is for both' {
        foreach ($version in 10, 11) {
            $global:Eu.Windows = $version
            $ids = @((Get-EuData 'tweaks').tweaks).id
            foreach ($id in 'game-mode', 'gpu-scheduling', 'usage-data', 'windows-update') { $ids | Should -Contain $id }
            @((Get-EuData 'debloat').special).name | Should -Be @('Edge', 'OneDrive', 'Copilot')
            @((Get-EuData 'debloat').neverList) | Should -Contain 'Microsoft.WindowsStore'
        }
    }

    It 'never turns off the service that Windows 10 needs for its free security updates' {
        $global:Eu.Windows = 10
        foreach ($tweak in @((Get-EuData 'tweaks').tweaks)) {
            @($tweak.actions | Where-Object { $_.type -eq 'service' }).name | Should -Not -Contain 'DiagTrack' -Because $tweak.id
        }
        $global:Eu.Windows = 11
        @((Get-EuTweak -Id 'usage-data').actions | Where-Object { $_.type -eq 'service' }).name | Should -Contain 'DiagTrack'
    }

    It 'warns about every working app that can not be installed again, and never ticks it' {
        $global:Eu.Windows = 10
        $data = Get-EuData 'debloat'
        foreach ($package in 'Microsoft.MSPaint', 'Microsoft.Microsoft3DViewer', 'Microsoft.MixedReality.Portal') {
            @(@($data.special) + @($data.commonJunk) | ForEach-Object { $_.packages }) | Should -Not -Contain $package
            $entry = @($data.usefulToSome | Where-Object { $_.packages -contains $package })
            $entry[0].warning | Should -BeLike "You can't install it again.*"
        }
    }

    It 'asks Windows 10 for the smallest amount of usage data that Home and Pro have' {
        foreach ($case in @(10, 1), @(11, 0)) {
            $global:Eu.Windows = $case[0]
            $set = @((Get-EuTweak -Id 'usage-data').actions | Where-Object { $_.name -eq 'AllowTelemetry' })
            $set.Count | Should -Be 1
            $set[0].apply | Should -Be $case[1]
        }
    }
}

Describe 'Fitting any screen' {
    It 'draws the design as it is at its own size' {
        $fit = Get-EuFit 1040 700
        $fit.Scale | Should -Be 1
        $fit.Short | Should -BeFalse
        $fit.Narrow | Should -BeFalse
        (Get-EuFit 940 620).Narrow | Should -BeTrue
    }
    It 'draws a <Width> x <Height> window at <Scale>, short: <Short>' -ForEach @(
        @{ Width = 940; Height = 620; Scale = 1; Short = $true }
        @{ Width = 1092; Height = 566; Scale = 0.9; Short = $true }
        @{ Width = 800; Height = 464; Scale = 0.85; Short = $true }
        @{ Width = 1920; Height = 1032; Scale = 1.275; Short = $false }
        @{ Width = 3440; Height = 1392; Scale = 1.575; Short = $false }
        @{ Width = 3840; Height = 2112; Scale = 2.2; Short = $false }
    ) {
        $fit = Get-EuFit $Width $Height
        $fit.Scale | Should -Be $Scale
        $fit.Short | Should -Be $Short
    }
    It 'always leaves room for the tabs and the footer' {
        foreach ($width in 800, 940, 1040, 1920, 3840) {
            foreach ($height in 464, 530, 620, 700, 1032, 2112) {
                $scale = (Get-EuFit $width $height).Scale
                $height / $scale | Should -BeGreaterOrEqual 540
                $width / $scale | Should -BeGreaterOrEqual 940
            }
        }
    }
    It 'opens inside every screen, and bigger on a bigger one' {
        (Get-EuStartSize 1920 1032).Width | Should -BeGreaterThan 1040
        $last = 0
        foreach ($area in @(910, 464), @(1092, 566), @(1280, 672), @(1920, 1032), @(2560, 1392), @(3840, 2112)) {
            $size = Get-EuStartSize $area[0] $area[1]
            $size.Width | Should -BeLessOrEqual $area[0]
            $size.Height | Should -BeLessOrEqual $area[1]
            $size.MinHeight | Should -BeLessOrEqual $size.Height
            $size.Width | Should -BeGreaterOrEqual $last
            $last = $size.Width
        }
    }
}

Describe 'The one place that changes Windows' {
    It 'refuses before a restore point' {
        Use-TestState -Restore none
        $script:ran = $false
        { Invoke-EuWrite -Kind registry -Target x -Do { $script:ran = $true } } | Should -Throw
        $script:ran | Should -BeFalse
    }

    It 'lets the restore point and the virus scan through' {
        Use-TestState -Restore none
        Invoke-EuWrite -Kind restore -Target a -Do { 'a' } | Should -Be 'a'
        Invoke-EuWrite -Kind scan -Target b -Do { 'b' } | Should -Be 'b'
    }

    It 'only records in preview' {
        Use-TestState -Preview
        $script:ran = $false
        Invoke-EuWrite -Kind registry -Target x -Do { $script:ran = $true }
        $script:ran | Should -BeFalse
        $global:Eu.Writes[0].Target | Should -Be 'x'
    }

    It 'throws with the exit code of a tool' {
        Use-TestState
        $shell = (Get-Process -Id $PID).Path
        { Invoke-EuNative -File $shell -Arguments '-NoProfile', '-Command', 'exit 3' } | Should -Throw '*exit code 3*'
        (Invoke-EuNative -File $shell -Arguments '-NoProfile', '-Command', 'exit 3' -Ok 0, 3).ExitCode | Should -Be 3
    }
}

Describe 'The signed-in user' {
    BeforeEach { Initialize-Eu }

    It 'writes to the other account when the desktop belongs to someone else' {
        Mock Get-EuCurrentSid { 'S-admin' }
        Mock Get-EuExplorerSid { 'S-person' }
        Mock Get-EuProfilePath { 'C:\Users\person' }
        Resolve-EuPath 'HKCU:\Software\X' | Should -Be 'Registry::HKEY_USERS\S-person\Software\X'
        (Get-EuUser).LocalAppData | Should -Be 'C:\Users\person\AppData\Local'
        (Get-EuUser).Same | Should -BeFalse
    }

    It 'stops when Windows cannot say whose desktop it is' {
        Mock Get-EuCurrentSid { 'S-admin' }
        Mock Get-EuExplorerSid { throw 'broken' }
        { Resolve-EuPath 'HKCU:\Software\X' } | Should -Throw '*Restart the PC*'
    }

    It 'uses the current account when the desktop is not running' {
        Mock Get-EuCurrentSid { 'S-admin' }
        Mock Get-EuExplorerSid { }
        Resolve-EuPath 'HKCU:\Software\X' | Should -Be 'HKCU:\Software\X'
        Resolve-EuPath 'HKLM:\Software\X' | Should -Be 'HKLM:\Software\X'
        (Get-EuUser).Same | Should -BeTrue
    }
}

Describe 'Every tweak in preview' {
    It 'records writes both ways and reads nothing: <Id>' -ForEach $script:tweakIds {
        Use-TestState -Preview
        if ($Windows) { $global:Eu.Windows = $Windows }
        foreach ($way in 'Apply', 'Default') {
            $result = Invoke-EuTweak -Id $Id -Way $way
            $result.Status | Should -Be 'done' -Because $result.Detail
        }
        $global:Eu.Writes.Count | Should -BeGreaterThan 1
    }
}

Describe 'Registry tweaks on a pretend registry' {
    BeforeEach {
        Use-TestState
        $script:store = @{}
        $script:broken = ''
        Mock Get-EuRegistryValue {
            $full = "$Path|$Name"
            New-Object psobject -Property @{ Exists = $script:store.ContainsKey($full); Value = $script:store[$full]; ValueKind = $null }
        }
        Mock Set-EuRegistryValue {
            if ($Name -eq $script:broken) { throw 'Refused.' }
            $script:store["$Path|$Name"] = $Value
        }
        Mock Remove-EuRegistryValue { $script:store.Remove("$Path|$Name") }
        Mock Set-EuMouseSpeed { }
    }

    It 'goes on, reads back, and goes back on Windows <_>' -ForEach 10, 11 {
        $global:Eu.Windows = $_
        $ids = @((Get-EuData 'tweaks').tweaks | Where-Object {
                -not @($_.actions | Where-Object { $_.type -notlike 'registry*' }).Count } | ForEach-Object { $_.id })
        $ids.Count | Should -BeGreaterThan 10
        foreach ($id in $ids) {
            # Left alone without a value (see "does not turn Memory Integrity on where it never was").
            foreach ($a in @((Get-EuTweak -Id $id).actions | Where-Object { $_.default.onlyIfThere })) { $script:store["$($a.path)|$($a.name)"] = $a.default.value }
            foreach ($way in 'Apply', 'Default') {
                (Invoke-EuTweak -Id $id -Way $way).Status | Should -Be 'done'
                @(Test-EuTweak -Id $id -Way $way) | Should -BeNullOrEmpty -Because "$id $way"
            }
        }
    }

    It 'reports a value that did not stick' {
        [void](Invoke-EuTweak -Id 'game-mode')
        $script:store.Clear()
        @(Test-EuTweak -Id 'game-mode' -Way Apply) | Should -Be @('AllowAutoGameMode', 'AutoGameModeEnabled')
    }

    It 'says what failed and that the rest was changed' {
        $script:broken = 'AllowAutoGameMode'
        $result = Invoke-EuTweak -Id 'game-mode'
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*AllowAutoGameMode: Refused.*The rest was changed.'
    }

    It 'changes one pair in a list and keeps the others in order' {
        Set-EuListItem -Text 'A=1;SwapEffectUpgradeEnable=0;B=2;' -Key SwapEffectUpgradeEnable -Value 1 |
            Should -Be 'A=1;SwapEffectUpgradeEnable=1;B=2;'
        Set-EuListItem -Text 'A=1;' -Key B -Value 2 | Should -Be 'A=1;B=2;'
        Set-EuListItem -Text '' -Key B -Value 2 | Should -Be 'B=2;'
        Set-EuListItem -Text 'A=1;B=2;' -Key A -Value $null | Should -Be 'B=2;'
    }

    It 'tells the running desktop about the mouse, both ways' {
        [void](Invoke-EuTweak -Id 'mouse-acceleration' -Way Apply)
        [void](Invoke-EuTweak -Id 'mouse-acceleration' -Way Default)
        Should -Invoke Set-EuMouseSpeed -ParameterFilter { $Speed -eq 0 -and $Threshold1 -eq 0 -and $Threshold2 -eq 0 } -Times 1 -Exactly
        Should -Invoke Set-EuMouseSpeed -ParameterFilter { $Speed -eq 1 -and $Threshold1 -eq 6 -and $Threshold2 -eq 10 } -Times 1 -Exactly
    }

    It 'asks for one screen refresh after a theme change' {
        [void](Invoke-EuTweak -Id 'transparency')
        $global:Eu.Broadcast | Should -BeTrue
    }

    It 'runs the extra steps when Windows Update goes back on' {
        function Repair-EuUpdateDefault { New-EuResult -Name 'Update Medic' -Status failed -Detail 'No.' }
        Mock Invoke-EuServiceAction { 'done' }
        Mock Invoke-EuTaskAction { 'done' }
        (Invoke-EuTweak -Id 'windows-update' -Way Default).Detail | Should -BeLike '*Update Medic: No.*'
    }
}

Describe 'Services and scheduled tasks' {
    BeforeEach {
        Use-TestState
        # On Windows 10 this tweak has no service (tested below).
        $global:Eu.Windows = 11
        Mock Set-EuRegistryValue { }
        Mock Remove-EuRegistryValue { }
        Mock Set-Service { }
        Mock Stop-Service { }
        Mock Start-Service { }
        Mock Disable-ScheduledTask { }
        Mock Enable-ScheduledTask { }
        Mock Get-Service { New-Object psobject -Property @{ Status = 'Running'; StartType = 'Disabled' } }
        Mock Get-ScheduledTask {
            foreach ($name in 'Consolidator', 'UsbCeip', 'Microsoft Compatibility Appraiser', 'Other') {
                New-Object psobject -Property @{ TaskName = $name; TaskPath = "$TaskPath"; State = 'Disabled' }
            }
        }
    }

    It 'disables and stops the service and only the named tasks' {
        (Invoke-EuTweak -Id 'usage-data').Status | Should -Be 'done'
        Should -Invoke Set-Service -Times 1 -Exactly
        Should -Invoke Stop-Service -Times 1 -Exactly
        Should -Invoke Disable-ScheduledTask -ParameterFilter { $TaskName -eq 'Other' } -Times 0 -Exactly
    }

    It 'turns off the same tasks on Windows 10, but no service, whichever way it goes' {
        $global:Eu.Windows = 10
        foreach ($way in 'Apply', 'Default') { (Invoke-EuTweak -Id 'usage-data' -Way $way).Status | Should -Be 'done' }
        Should -Invoke Disable-ScheduledTask -ParameterFilter { $TaskName -eq 'Consolidator' } -Times 1
        foreach ($command in 'Set-Service', 'Stop-Service', 'Start-Service') { Should -Invoke $command -Times 0 -Exactly }
    }

    It 'turns a service off once more when Windows switched it back on in the meantime' {
        Mock Get-Service {
            $type = 'Manual'
            if ($script:sets -gt 1) { $type = 'Disabled' }
            New-Object psobject -Property @{ Status = 'Running'; StartType = $type }
        }
        $script:sets = 0
        Mock Set-Service { $script:sets++ }
        (Invoke-EuTweak -Id 'usage-data').Status | Should -Be 'done'
        $script:sets | Should -Be 2
        @(Test-EuTweak -Id 'usage-data') | Should -Not -Contain 'DiagTrack'
    }

    It 'treats a missing service and missing tasks as nothing to do' {
        Mock Get-Service { }
        Mock Get-ScheduledTask { }
        (Invoke-EuTweak -Id 'usage-data').Status | Should -Be 'done'
        Should -Invoke Set-Service -Times 0 -Exactly
    }

    It 'leaves tasks that a normal PC keeps off' {
        $action = New-Object psobject -Property @{ type = 'task'; path = '\X\'; names = @('*'); apply = 'Disabled'; default = 'Enabled'; normallyOff = @('Other') }
        [void](Invoke-EuTaskAction -Action $action -Way Default)
        Should -Invoke Enable-ScheduledTask -ParameterFilter { $TaskName -eq 'Other' } -Times 0 -Exactly
        Should -Invoke Enable-ScheduledTask -Times 3 -Exactly
        @(Test-EuTaskAction -Action $action -Way Default) | Should -Not -Contain 'Other'
        [void](Invoke-EuTaskAction -Action $action -Way Apply)
        Should -Invoke Disable-ScheduledTask -Times 4 -Exactly
    }

    It 'turns on a task Windows switches by itself, but accepts it being off later' {
        $action = New-Object psobject -Property @{ type = 'task'; path = '\X\'; names = @('*'); apply = 'Disabled'; default = 'Enabled'; windowsDecides = @('Other') }
        [void](Invoke-EuTaskAction -Action $action -Way Default)
        Should -Invoke Enable-ScheduledTask -ParameterFilter { $TaskName -eq 'Other' } -Times 1 -Exactly
        Mock Get-ScheduledTask { New-Object psobject -Property @{ TaskName = 'Other'; TaskPath = "$TaskPath"; State = 'Disabled' } }
        @(Test-EuTaskAction -Action $action -Way Default) | Should -BeNullOrEmpty
        Mock Get-ScheduledTask { New-Object psobject -Property @{ TaskName = 'Other'; TaskPath = "$TaskPath"; State = 'Ready' } }
        @(Test-EuTaskAction -Action $action -Way Apply) | Should -Contain 'Other'
    }

    It 'reports a task Windows refuses without failing the tweak, and does not check it' {
        Mock Disable-ScheduledTask { if ($TaskName -eq 'UsbCeip') { throw 'Access is denied.' } }
        $result = Invoke-EuTweak -Id 'usage-data'
        $result.Status | Should -Be 'done'
        $result.Detail | Should -BeLike '*UsbCeip*'
        Mock Get-ScheduledTask { New-Object psobject -Property @{ TaskName = 'UsbCeip'; TaskPath = "$TaskPath"; State = 'Ready' } }
        Mock Test-EuRegistryAction { }
        @(Test-EuTweak -Id 'usage-data') | Should -Not -Contain 'UsbCeip'
    }

    It 'does not hide any other task error' {
        Mock Disable-ScheduledTask { throw 'The service is broken.' }
        (Invoke-EuTweak -Id 'usage-data').Status | Should -Be 'failed'
    }
}

Describe 'Power and network' {
    BeforeEach { Use-TestState }

    It 'edits the current plan and never switches to another' {
        Mock Invoke-EuNative { }
        (Invoke-EuTweak -Id 'usb-power-saving').Status | Should -Be 'done'
        Should -Invoke Invoke-EuNative -ParameterFilter { $Arguments -contains 'SCHEME_CURRENT' } -Times 3 -Exactly
    }

    It 'leaves DNS alone on a connection with a typed-in address' {
        Mock Get-NetAdapter {
            foreach ($i in 1, 2) { New-Object psobject -Property @{ Name = "Net $i"; Status = 'Up'; InterfaceIndex = $i; InterfaceGuid = "$i" } }
        }
        Mock Get-DnsClientServerAddress { }
        Mock Set-DnsClientServerAddress { }
        Mock Get-NetIPInterface { New-Object psobject -Property @{ Dhcp = @{ '1' = 'Enabled'; '2' = 'Disabled' }["$InterfaceIndex"] } }
        foreach ($way in 'Apply', 'Default') {
            $result = Invoke-EuTweak -Id 'custom-dns' -Way $way
            $result.Status | Should -Be 'done'
            $result.Detail | Should -BeLike '*left alone: Net 2.'
        }
        Should -Invoke Set-DnsClientServerAddress -ParameterFilter { "$InterfaceIndex" -eq '1' } -Times 2 -Exactly
        Should -Invoke Set-DnsClientServerAddress -ParameterFilter { "$InterfaceIndex" -eq '2' } -Times 0 -Exactly
    }

    It 'does not turn Memory Integrity on where it never was' {
        $global:Eu.Windows = 11
        Mock Get-EuRegistryValue { New-Object psobject -Property @{ Exists = $false; Value = $null; ValueKind = $null } }
        Mock Set-EuRegistryValue { throw 'changed' }
        # Turning it off must not make the value either, or the way back would turn it on.
        foreach ($way in 'Apply', 'Default') {
            (Invoke-EuTweak -Id 'memory-integrity' -Way $way).Status | Should -Be 'skipped'
            @(Test-EuTweak -Id 'memory-integrity' -Way $way) | Should -BeNullOrEmpty
        }
    }

    It 'skips the network tweaks when there is no adapter' {
        Mock Get-NetAdapter { }
        (Invoke-EuTweak -Id 'custom-dns').Status | Should -Be 'skipped'
        (Invoke-EuTweak -Id 'network-adapter').Status | Should -Be 'skipped'
    }

    It 'resets the adapter property by its display name' {
        Mock Get-NetAdapter { New-Object psobject -Property @{ Name = 'Ethernet'; Status = 'Up' } }
        Mock Get-NetAdapterAdvancedProperty { New-Object psobject -Property @{ DisplayName = 'Energy Efficient Ethernet'; RegistryValue = @('0') } }
        Mock Reset-NetAdapterAdvancedProperty { }
        (Invoke-EuTweak -Id 'network-adapter' -Way Default).Status | Should -Be 'done'
        Should -Invoke Get-NetAdapterAdvancedProperty -ParameterFilter { $RegistryKeyword -eq '`*EEE' }
        Should -Invoke Reset-NetAdapterAdvancedProperty -ParameterFilter { $DisplayName -eq 'Energy Efficient Ethernet' } -Times 1 -Exactly
    }
}

Describe 'Starting as administrator' {
    It 'starts from the file, or downloads again, or gives up' {
        Get-EuStartArgument -Path 'C:\a b\ez-util.ps1' -Url 'https://x/y' | Should -BeLike '*-STA -File "C:\a b\ez-util.ps1"'
        Get-EuStartArgument -Url 'https://x/y' | Should -BeLike "*-Command `"irm 'https://x/y' | iex`""
        Get-EuStartArgument | Should -BeNullOrEmpty
    }
}

Describe 'Round trip on a real Windows test machine' -Tag 'Windows' -Skip:(-not $script:canChange) {
    BeforeAll {
        Initialize-Eu
        $global:Eu.Restore = 'declined'

        # Remembers what is on the machine before a tweak, and puts exactly that back.
        function Save-FirstState($tweak) {
            foreach ($a in @($tweak.actions)) {
                if ($a.type -like 'registry*') {
                    $path = Resolve-EuPath $a.path
                    @{ Type = 'registry'; Path = $path; Name = $a.name; Old = (Get-EuRegistryValue -Path $path -Name $a.name) }
                }
                elseif ($a.type -eq 'service') {
                    $s = Get-EuService -Name $a.name
                    if ($s) { @{ Type = 'service'; Name = $a.name; Startup = [string]$s.StartType; Running = $s.Status -eq 'Running' } }
                }
                elseif ($a.type -eq 'task') {
                    foreach ($t in @(Get-EuTask -Action $a)) { @{ Type = 'task'; Name = $t.TaskName; Path = $t.TaskPath; Off = [string]$t.State -eq 'Disabled' } }
                }
                elseif ($a.type -eq 'powercfg') {
                    @{ Type = 'powercfg'; Action = $a; Old = (Get-EuPowerValue -Subgroup $a.subgroup -Setting $a.setting) }
                }
                elseif ($a.type -eq 'dns') {
                    foreach ($n in @(Get-EuAdapter -Up)) {
                        $list = @(foreach ($stack in 'Tcpip', 'Tcpip6') {
                                $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$stack\Parameters\Interfaces\$($n.InterfaceGuid)"
                                if (Test-Path -LiteralPath $key) { ([string](Get-EuRegistryValue -Path $key -Name 'NameServer').Value) -split '[ ,]' }
                            }) | Where-Object { $_ }
                        @{ Type = 'dns'; Index = $n.InterfaceIndex; Addresses = [string[]]@($list) }
                    }
                }
                elseif ($a.type -eq 'netAdapterProperty') {
                    foreach ($i in @(Get-EuAdapterSetting -Keyword $a.keyword)) {
                        @{ Type = 'adapter'; Adapter = $i.Adapter; Keyword = $a.keyword; Value = [string]@($i.Property.RegistryValue)[0] }
                    }
                }
            }
        }

        # Service "Running" is left out: Windows starts and stops these by itself.
        function Compare-FirstState($before, $after) {
            for ($i = 0; $i -lt @($before).Count; $i++) {
                $b = @($before)[$i]; $a = @($after)[$i]
                switch ($b.Type) {
                    'registry' { $x = "$($b.Old.Exists) $($b.Old.Value)"; $y = "$($a.Old.Exists) $($a.Old.Value)" }
                    'service' { $x = $b.Startup; $y = $a.Startup }
                    'task' { $x = "off=$($b.Off)"; $y = "off=$($a.Off)" }
                    'powercfg' { $x = "$($b.Old.AC) $($b.Old.DC)"; $y = "$($a.Old.AC) $($a.Old.DC)" }
                    'dns' { $x = "$($b.Addresses)"; $y = "$($a.Addresses)" }
                    default { $x = $b.Value; $y = $a.Value }
                }
                if ($x -ne $y) { "$($b.Name) was '$x', now '$y'" }
            }
        }

        function Add-ReportNote([string]$text) {
            Write-Host $text
            if ($env:EZUTIL_NOTES) { Add-Content -LiteralPath $env:EZUTIL_NOTES -Value $text }
        }

        function Restore-FirstState($saved) {
            foreach ($s in @($saved)) {
                switch ($s.Type) {
                    'registry' {
                        if ($s.Old.Exists) { Set-EuRegistryValue -Path $s.Path -Name $s.Name -Value $s.Old.Value -ValueKind $s.Old.ValueKind }
                        else { Remove-EuRegistryValue -Path $s.Path -Name $s.Name }
                    }
                    'service' {
                        if (-not $s.Running) { Stop-Service -Name $s.Name -Force }
                        Set-Service -Name $s.Name -StartupType $s.Startup
                    }
                    'task' {
                        try {
                            if ($s.Off) { Disable-ScheduledTask -TaskName $s.Name -TaskPath $s.Path -ErrorAction Stop | Out-Null }
                            else { Enable-ScheduledTask -TaskName $s.Name -TaskPath $s.Path -ErrorAction Stop | Out-Null }
                        }
                        catch { Write-Host "Could not put back the task $($s.Name): $($_.Exception.Message)" }
                    }
                    'powercfg' {
                        $back = New-Object psobject -Property @{ subgroup = $s.Action.subgroup; setting = $s.Action.setting; applyAC = $s.Old.AC; applyDC = $s.Old.DC }
                        [void](Invoke-EuPowerAction -Action $back -Way Apply)
                    }
                    'dns' {
                        if ($s.Addresses.Count) { Set-DnsClientServerAddress -InterfaceIndex $s.Index -ServerAddresses $s.Addresses }
                        else { Set-DnsClientServerAddress -InterfaceIndex $s.Index -ResetServerAddresses }
                    }
                    'adapter' {
                        $name = [System.Management.Automation.WildcardPattern]::Escape($s.Adapter)
                        $keyword = [System.Management.Automation.WildcardPattern]::Escape($s.Keyword)
                        Set-NetAdapterAdvancedProperty -Name $name -RegistryKeyword $keyword -RegistryValue $s.Value
                    }
                }
            }
        }
    }

    # Every tweak in the data, so a new one can never be left out.
    It 'goes on, checks, goes back to the default, checks, and ends as it began: <Id>' -ForEach @(
        ((Get-Content (Join-Path (Split-Path -Parent $PSScriptRoot) 'config/tweaks.json') -Raw | ConvertFrom-Json).tweaks | ForEach-Object { @{ Id = $_.id; Windows = $_.windows } })
    ) {
        # One that is only for Windows 10 or 11 is tested on every machine too, with the list it is in.
        $global:Eu.Windows = Get-EuWindows
        if ($Windows) { $global:Eu.Windows = $Windows }
        $tweak = Get-EuTweak -Id $Id
        $type = @($tweak.actions)[0].type
        if ($type -eq 'netAdapterProperty' -and -not @(Get-EuAdapterSetting -Keyword '*EEE').Count) {
            Set-ItResult -Skipped -Because 'no adapter on this machine has Energy-Efficient Ethernet'
            return
        }
        if ($type -eq 'dns' -and -not @(Get-EuAdapter -Up).Count) {
            Set-ItResult -Skipped -Because 'this machine has no physical adapter that is up'
            return
        }
        if ($type -eq 'powercfg') {
            try { [void](Get-EuPowerValue -Subgroup $tweak.actions[0].subgroup -Setting $tweak.actions[0].setting) }
            catch {
                Set-ItResult -Skipped -Because "this machine does not have the setting: $($_.Exception.Message)"
                return
            }
        }
        $first = @(Save-FirstState $tweak)
        try {
            # Such a tweak leaves a PC without the value alone. Check that, then act as if Windows made the value.
            foreach ($action in @($tweak.actions | Where-Object { $_.default.onlyIfThere })) {
                if ((Get-EuRegistryValue -Path $action.path -Name $action.name).Exists) { continue }
                (Invoke-EuTweak -Id $Id -Way Apply).Status | Should -Be 'skipped'
                (Get-EuRegistryValue -Path $action.path -Name $action.name).Exists | Should -BeFalse
                Set-EuRegistryValue -Path $action.path -Name $action.name -Value $action.default.value -ValueKind $action.kind
            }
            foreach ($way in 'Apply', 'Default') {
                $result = Invoke-EuTweak -Id $Id -Way $way
                Write-Host "$Id $way : $($result.Status) $($result.Detail)"
                $result.Status | Should -Be 'done' -Because $result.Detail
                @(Test-EuTweak -Id $Id -Way $way) | Should -BeNullOrEmpty
            }
            # A test machine is not always at the Windows default to begin with, so this is noted, not judged.
            $other = @(Compare-FirstState $first @(Save-FirstState $tweak))
            if ($other.Count) { Add-ReportNote "$Id : after going back, this machine differs from how it started: $($other -join '; ')" }
        }
        finally { Restore-FirstState $first }
        $own = @(foreach ($a in $tweak.actions) { if ($a.windowsDecides -is [bool]) { $a.name } else { $a.windowsDecides } }) | Where-Object { $_ }
        @(Compare-FirstState $first @(Save-FirstState $tweak) | Where-Object { $own -notcontains ($_ -replace " was '.*$") }) |
            Should -BeNullOrEmpty -Because 'the test must leave the machine as it was'
    }
}
