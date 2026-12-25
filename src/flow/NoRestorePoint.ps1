# Shown when Windows could not make a restore point. Nothing has changed yet.

function New-EuNoRestorePage {
    Set-EuSide -Title 'No restore point' -Text 'Nothing has changed so far.' -Buttons @(
        (New-EuButton -Text 'Try again' -Style EuGo -Do retry -Height 46),
        (New-EuButton -Text 'Stop here' -Style EuGoAlt -Do stop)
    )
    $icon = New-EuIcon (Get-EuIconData 'Triangle') 40 warn -Thickness 1.6
    $icon.HorizontalAlignment = 'Left'
    $words = New-EuStack -Gap 8 -Children @(
        (New-EuHeading (ConvertTo-EuText "Windows couldn't make a restore point") -Size 26 -Line 32 -Tracking -0.01),
        (New-EuText (ConvertTo-EuText "If you continue, you can't roll everything back.") -Size 16 -Line 24 -Color sub)
    )
    # Not in the left panel. There it would stand where "Clean now" was, and a second click would hit it.
    $anyway = New-EuButton -Text 'Continue anyway' -Style EuSecond -Do continue -Height 40
    $anyway.HorizontalAlignment = 'Left'
    Set-EuColor $anyway ([Windows.Controls.Control]::ForegroundProperty) warn
    New-EuPage -Children @($icon, $words, $anyway) -Gap 18
}
