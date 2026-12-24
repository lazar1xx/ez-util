# Shown when Windows could not make a restore point. Nothing has changed yet.

function New-EuNoRestorePage {
    $icon = New-EuIcon (Get-EuIconData 'Triangle') 44 warn -Thickness 1.8
    $icon.HorizontalAlignment = 'Left'
    $words = New-EuStack -Gap 8 -Children @(
        (New-EuHeading (ConvertTo-EuText "Windows couldn't make a restore point") -Size 30 -Line 36 -Tracking -0.01),
        (New-EuText (ConvertTo-EuText "If you continue, you can't roll everything back. Nothing has changed so far.") -Size 16 -Line 24 -Color sub)
    )
    $anyway = New-EuButton -Text 'Continue anyway' -Style EuQuiet -Do continue -Height 48
    Set-EuColor $anyway ([Windows.Controls.Control]::ForegroundProperty) 'warn'
    $buttons = New-EuStack -Across -Gap 10 -Children @(
        (New-EuButton -Text 'Try again' -Style EuMain -Do retry -Height 48 -Padding '28,0'),
        (New-EuButton -Text 'Stop here' -Style EuSecond -Do stop -Height 48 -Padding '22,0'),
        $anyway
    )
    $all = New-EuStack -Gap 24 -Children @($icon, $words, $buttons)
    $all.VerticalAlignment = 'Center'
    $all.Margin = '88,24'
    New-EuScroll $all
}
