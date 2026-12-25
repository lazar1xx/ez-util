# Shown when Windows could not make a restore point. Nothing has changed yet.

function New-EuNoRestorePage {
    Set-EuSide -Title 'No restore point' -Text 'Nothing has changed so far.' -Buttons @(
        (New-EuButton -Text 'Try again' -Style EuGo -Do retry -Height 46),
        (New-EuButton -Text 'Stop here' -Style EuGoAlt -Do stop),
        (New-EuButton -Text 'Continue anyway' -Style EuGoQuiet -Do continue)
    )
    $icon = New-EuIcon (Get-EuIconData 'Triangle') 40 warn -Thickness 1.6
    $icon.HorizontalAlignment = 'Left'
    $words = New-EuStack -Gap 8 -Children @(
        (New-EuHeading (ConvertTo-EuText "Windows couldn't make a restore point") -Size 26 -Line 32 -Tracking -0.01),
        (New-EuText (ConvertTo-EuText "If you continue, you can't roll everything back.") -Size 16 -Line 24 -Color sub)
    )
    New-EuPage -Children @($icon, $words) -Gap 18
}
