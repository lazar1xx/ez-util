# The question asked when the window is closed during a job. It is part of the
# window, so it follows the theme and Escape means "keep it open".

function Show-EuCloseAsk {
    $ui = $global:EuUi
    $title = New-EuHeading "Close $($global:Eu.Name)?" -Size 20 -Line 25
    $text = New-EuText (ConvertTo-EuText "$($global:Eu.Name) is still working. It can close after the current step.") -Line 22 -Color sub
    $close = New-EuButton -Text 'Close after this step' -Style EuSecond -Do closeafter -Height 46 -Padding '18,0'
    $keep = New-EuButton -Text 'Keep it open' -Style EuMain -Do keepopen -Height 46
    $buttons = New-EuStack -Across -Gap 10 -Children @($close, $keep)
    $buttons.HorizontalAlignment = 'Right'
    $card = New-EuBorder -Child (New-EuStack -Gap 14 -Children @($title, $text, $buttons)) -Background panel -Brush line2 -Thickness '1' -Radius 14 -Padding '26,24'
    $card.Width = 440
    $card.HorizontalAlignment = 'Center'
    $card.VerticalAlignment = 'Center'
    $shade = New-Object Windows.Shapes.Rectangle
    Set-EuColor $shade ([Windows.Shapes.Shape]::FillProperty) 'bg'
    $shade.Opacity = 0.85

    $ui.Ask.Children.Clear()
    [void]$ui.Ask.Children.Add($shade)
    [void]$ui.Ask.Children.Add($card)
    Set-EuName $ui.Ask "Close $($global:Eu.Name)?"
    $ui.Ask.Visibility = 'Visible'
    $ui.Main.IsEnabled = $false
    $ui.Root.UpdateLayout()
    [void]$keep.Focus()
}

function Hide-EuCloseAsk {
    $ui = $global:EuUi
    $ui.Ask.Visibility = 'Collapsed'
    $ui.Ask.Children.Clear()
    $ui.Main.IsEnabled = $true
}

# The person chose to close. The window goes once the current step is over.
function Close-EuAfterStep {
    $ui = $global:EuUi
    Hide-EuCloseAsk
    $ui.CloseAfter = $true
    $job = $global:Eu.Job
    if ($job -and $job.State -eq 'asking') { Send-EuAnswer stop }
    elseif ($job -and $job.State -eq 'running') { Stop-EuJob }
    else { $ui.Window.Close() }
}
