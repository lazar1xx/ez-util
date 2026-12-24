# Tells Windows about changed settings so they count without signing out.

function Add-EuNativeType {
    if ('EuNative.User32' -as [type]) { return }
    Add-Type -Namespace EuNative -Name User32 -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true)]
public static extern bool SystemParametersInfo(uint action, uint param, int[] value, uint flags);
[DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
public static extern System.IntPtr SendMessageTimeout(System.IntPtr window, uint message, System.IntPtr wparam, string lparam, uint flags, uint timeout, out System.IntPtr result);
'@
}

# SPI_SETMOUSE. The registry is written separately, so this only tells the running desktop.
function Set-EuMouseSpeed {
    param([int]$Speed, [int]$Threshold1, [int]$Threshold2)
    Invoke-EuWrite -Kind system -Target "SPI_SETMOUSE $Speed $Threshold1 $Threshold2" -Do {
        Add-EuNativeType
        $values = [int[]]@($Threshold1, $Threshold2, $Speed)
        if (-not [EuNative.User32]::SystemParametersInfo(4, 0, $values, 2)) {
            throw 'The mouse change will count after you sign out and in again.'
        }
    }
}

# WM_SETTINGCHANGE to every window, once for a whole group of changes.
function Send-EuSettingChange {
    if (-not $global:Eu.Broadcast) { return }
    $global:Eu.Broadcast = $false
    Invoke-EuWrite -Kind system -Target 'WM_SETTINGCHANGE' -Do {
        Add-EuNativeType
        $result = [IntPtr]::Zero
        [void][EuNative.User32]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [IntPtr]::Zero, 'ImmersiveColorSet', 2, 2000, [ref]$result)
    }
}
