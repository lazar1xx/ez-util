# Removing Store apps, for everyone on the PC and for new accounts. Copilot is one of them.

function Get-EuDebloatEntry {
    param([Parameter(Mandatory = $true)][string]$Name)
    $data = Get-EuData 'debloat'
    @(@($data.special) + @($data.commonJunk) + @($data.usefulToSome) | Where-Object { $_.name -eq $Name -and $_.packages })
}

# Apps Windows or games need. Nothing on this list is ever removed, whatever a name pattern says.
function Test-EuNeverRemove {
    param([string]$PackageName)
    $never = @((Get-EuData 'debloat').neverList) + @('Microsoft.WebView2*', 'Microsoft.Win32WebViewHost*', 'Microsoft.StorePurchaseApp',
        'Microsoft.Xbox.TCUI', 'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.SecHealthUI')
    foreach ($item in $never) {
        if ($PackageName -like $item) { return $true }
    }
    $false
}

# Everything installed or waiting for new accounts that matches the name patterns.
function Find-EuAppPackage {
    param([Parameter(Mandatory = $true)][string[]]$Patterns)
    $installed = @()
    foreach ($type in 'Bundle', 'Main') {
        $installed += @(Get-AppxPackage -AllUsers -PackageTypeFilter $type -ErrorAction Stop | Where-Object {
                $name = $_.Name
                @($Patterns | Where-Object { $name -like $_ }).Count
            })
    }
    $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object {
            $name = $_.DisplayName
            @($Patterns | Where-Object { $name -like $_ }).Count
        })
    New-Object psobject -Property @{ Installed = $installed; Provisioned = $provisioned }
}

# A package that is only staged is not on anyone's account any more.
function Test-EuStillInstalled {
    param($Package)
    $people = @($Package.PackageUserInformation | Where-Object { $_ })
    if (-not $people.Count) { return $true }
    @($people | Where-Object { [string]$_.InstallState -match '^Installed' }).Count -gt 0
}

function Remove-EuApp {
    param([Parameter(Mandatory = $true)][string]$Name)
    $entry = @(Get-EuDebloatEntry -Name $Name)
    if (-not $entry.Count) { return New-EuResult -Name $Name -Status failed -Group app -Detail 'Easy Util does not know this app. Nothing was removed.' }
    $patterns = @($entry[0].packages)

    if ($global:Eu.Preview) {
        foreach ($pattern in $patterns) { Invoke-EuWrite -Kind appx -Target "remove $pattern" }
        return New-EuResult -Name $Name -Status done -Group app
    }

    try { $found = Find-EuAppPackage -Patterns $patterns }
    catch { return New-EuResult -Name $Name -Status failed -Group app -Detail (ConvertTo-EuText "Windows could not look for this app, so it was left alone.") }

    $protected = 0
    $installed = @()
    foreach ($package in $found.Installed) {
        if ((Test-EuNeverRemove $package.Name) -or $package.NonRemovable -or $package.IsFramework) { $protected++ }
        else { $installed += $package }
    }
    $provisioned = @()
    foreach ($package in $found.Provisioned) {
        if (Test-EuNeverRemove $package.DisplayName) { $protected++ }
        else { $provisioned += $package }
    }
    if (-not $installed.Count -and -not $provisioned.Count) {
        $why = 'Not on this PC.'
        if ($protected) { $why = 'Windows needs this, so it was left alone.' }
        return New-EuResult -Name $Name -Status skipped -Group app -Detail $why
    }

    # New accounts first, so nothing installs it again while the rest is removed.
    $count = 0
    $total = $provisioned.Count + $installed.Count
    $errors = 0
    foreach ($package in $provisioned) {
        $packageName = $package.PackageName
        Set-EuProgress -Part ($count++ / $total)
        try {
            Invoke-EuWrite -Kind appx -Target "deprovision $packageName" -Do {
                Remove-AppxProvisionedPackage -Online -AllUsers -PackageName $packageName -ErrorAction Stop | Out-Null
            }
        }
        catch { $errors++; Write-Verbose $_.Exception.Message }
    }
    foreach ($package in $installed) {
        $fullName = $package.PackageFullName
        Set-EuProgress -Part ($count++ / $total)
        try {
            Invoke-EuWrite -Kind appx -Target "remove $fullName" -Do {
                Remove-AppxPackage -Package $fullName -AllUsers -ErrorAction Stop
            }
        }
        # Removing a bundle takes its packages with it, so the check below decides.
        catch { $errors++; Write-Verbose $_.Exception.Message }
    }

    try {
        $after = Find-EuAppPackage -Patterns $patterns
        $left = @($after.Installed | Where-Object { -not (Test-EuNeverRemove $_.Name) -and -not $_.NonRemovable -and (Test-EuStillInstalled $_) })
        $waiting = @($after.Provisioned | Where-Object { -not (Test-EuNeverRemove $_.DisplayName) })
    }
    catch { return New-EuResult -Name $Name -Status failed -Group app -Detail 'Could not check that the app is gone.' }

    if ($left.Count) { return New-EuResult -Name $Name -Status failed -Group app -Detail 'Windows would not remove this app. Close it, restart the PC and try again.' }
    if ($waiting.Count) { return New-EuResult -Name $Name -Status failed -Group app -Detail 'Removed, but new accounts on this PC may still get it.' }
    New-EuResult -Name $Name -Status done -Group app
}
