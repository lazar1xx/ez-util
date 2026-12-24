# Removes Edge for real on the Windows 11 test machine, then puts it back.
# The name keeps this file last: nothing else should run on a machine without Edge.

BeforeDiscovery {
    $onWindows11 = $false
    if ($env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT') {
        $system = Get-CimInstance -ClassName Win32_OperatingSystem
        $onWindows11 = $system.ProductType -eq 1 -and [int]$system.BuildNumber -ge 22000
    }
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')
}

AfterAll {
    Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Removing Edge for real' -Skip:(-not $onWindows11) {
    BeforeAll {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $marker = Join-Path (Get-EuUser).LocalAppData 'Microsoft\Edge\User Data\easyutil-marker.txt'
        New-Item -ItemType Directory -Path (Split-Path -Parent $marker) -Force | Out-Null
        Set-Content -LiteralPath $marker -Value 'keep me'
        $key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdateDev'
        $allowedBefore = (Get-EuRegistryValue -Path $key -Name 'AllowUninstall').Exists
        $stub = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe\MicrosoftEdge.exe"
        $stubBefore = Test-Path -LiteralPath $stub
        $result = Remove-EuEdge -Browser Chrome
        Write-Host "Edge: $($result.Status) $($result.Detail)"
    }
    AfterAll {
        Remove-Item -LiteralPath $marker -Force -ErrorAction SilentlyContinue
    }

    It 'removes Edge' {
        $result.Status | Should -Be 'done' -Because $result.Detail
        Get-EuEdgeExe | Should -BeNullOrEmpty
    }

    It 'keeps WebView2' {
        Test-EuWebView | Should -BeTrue
    }

    It 'keeps the Edge profile folder' {
        Get-Content -LiteralPath $marker | Should -Be 'keep me'
    }

    It 'leaves nothing from the unlock behind' {
        (Get-EuRegistryValue -Path $key -Name 'AllowUninstall').Exists | Should -Be $allowedBefore
        Test-Path -LiteralPath $stub | Should -Be $stubBefore
    }

    It 'can put Edge back' {
        $back = Invoke-EuRepair -Id 'edge-back'
        $back.Status | Should -Be 'done' -Because $back.Detail
        Get-EuEdgeExe | Should -Not -BeNullOrEmpty
    }
}
