# The real window, driven by its own click events. Windows only. Settings change
# only on GitHub's test machines.

BeforeDiscovery {
    $script:onWindows = [Environment]::OSVersion.Platform -eq 'Win32NT' -and
        [Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA'
    $script:canChange = $script:onWindows -and $env:GITHUB_ACTIONS -eq 'true'
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/ez-util.lib.ps1')
    if ([Environment]::OSVersion.Platform -eq 'Win32NT') { Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase }

    # A message box would stop the test run, so errors are collected instead.
    $script:errors = New-Object System.Collections.ArrayList
    function Show-EuError([string]$Text) { [void]$script:errors.Add($Text) }

    # Lets the window work for a moment, its timers included.
    function Step-Ui {
        $frame = New-Object Windows.Threading.DispatcherFrame
        $timer = New-Object Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(60)
        $timer.Tag = $frame
        $timer.Add_Tick({ $this.Stop(); $this.Tag.Continue = $false })
        $timer.Start()
        [Windows.Threading.Dispatcher]::PushFrame($frame)
    }
    function Wait-Ui([scriptblock]$Until, [int]$Seconds = 30, [string]$What = 'the screen') {
        $end = (Get-Date).AddSeconds($Seconds)
        while (-not (& $Until)) {
            if ((Get-Date) -gt $end) { throw "Waited too long for $What. View: $($global:EuUi.View), job: $($global:Eu.Job.State)." }
            Step-Ui
        }
    }
    function Open-TestWindow {
        $w = New-EuWindow -Theme Dark
        Add-EuWindowEvents $w
        $w.ShowInTaskbar = $false
        $w.WindowStartupLocation = 'Manual'
        $w.Left = -32000
        $w.Top = -32000
        $w.Show()
        # So the test machine's own setting does not change the theme halfway.
        $global:EuUi.ThemeTimer.Stop()
        Step-Ui
        $w
    }
    function Close-TestWindow {
        Close-EuJob -Force
        if ($global:EuUi) { $global:EuUi.CloseAfter = $true; $global:EuUi.Window.Close() }
        Remove-Variable Eu, EuUi -Scope Global -ErrorAction SilentlyContinue
    }

    # What a real click does: a box flips, a choice gets picked, then Click is raised.
    function Invoke-Click($Control) {
        if ($null -eq $Control) { throw 'There is no such control on this screen.' }
        $Control.IsEnabled | Should -BeTrue
        if ($Control -is [Windows.Controls.RadioButton]) { $Control.IsChecked = $true }
        elseif ($Control -is [Windows.Controls.CheckBox]) { $Control.IsChecked = -not $Control.IsChecked }
        $Control.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
        Step-Ui
    }
    function Invoke-ControlClick([string]$Id) { Invoke-Click $global:EuUi.Ids[$Id] }

    function Get-Tree($Element) {
        $Element
        if ($Element -isnot [Windows.DependencyObject]) { return }
        foreach ($child in [Windows.LogicalTreeHelper]::GetChildren($Element)) {
            if ($child -is [Windows.DependencyObject]) { Get-Tree $child }
        }
    }
    function Get-ScreenText {
        foreach ($e in @(Get-Tree $global:EuUi.Side) + @(Get-Tree $global:EuUi.Page)) {
            if ($e -is [Windows.Controls.TextBlock]) { $e.Text }
            elseif ($e -is [Windows.Controls.ContentControl] -and $e.Content -is [string]) { $e.Content }
        }
    }
}

AfterAll { Remove-Variable Eu, EuUi -Scope Global -ErrorAction SilentlyContinue }

Describe 'The window' -Skip:(-not $script:onWindows) {
    BeforeAll {
        Initialize-Eu -Preview
        $script:window = Open-TestWindow
    }
    AfterAll { Close-TestWindow }

    It 'gives every button a name and a place in the Tab order' {
        $views = @(Get-EuTabNames | ForEach-Object { @{ View = 'tab'; Tab = $_ } }) + @{ View = 'review'; Tab = 'Optimize' }
        foreach ($v in $views) {
            Set-EuView -View $v.View -Tab $v.Tab
            Step-Ui
            $buttons = @(Get-Tree $global:EuUi.Root | Where-Object { $_ -is [Windows.Controls.Primitives.ButtonBase] })
            $buttons.Count | Should -BeGreaterThan 10
            foreach ($b in $buttons) {
                [Windows.Automation.AutomationProperties]::GetName($b) | Should -Not -BeNullOrEmpty -Because "$($v.Tab) $($v.View) $($b.Uid) $($b.Name)"
                $b.Focusable | Should -BeTrue
            }
        }
    }

    It 'always says in the footer of Review how many settings and apps it is about' {
        $global:EuUi.Mode = 'Gaming'
        Set-EuView -View review -Tab Optimize
        $picks = Get-EuReviewPicks
        $picks.Apps.Count | Should -BeGreaterThan 10
        $global:EuUi.FootHead.Text | Should -Be "$($picks.Tweaks.Count) settings to change, $($picks.Apps.Count) apps to remove"
        Set-EuView -View tab -Tab Optimize
    }

    It 'fits a small laptop screen without scrolling to the last choice, with the list of Windows <_>' -ForEach 10, 11 {
        $before = $global:Eu.Windows
        $global:Eu.Windows = $_
        $last = @((Get-EuData 'content').Start)[-1].name
        function Get-Edge($Control, [string]$Side) {
            $corner = New-Object Windows.Point 0, 0
            if ($Side -eq 'Bottom' -or $Side -eq 'Right') { $corner = New-Object Windows.Point $Control.ActualWidth, $Control.ActualHeight }
            $at = $Control.TransformToAncestor($global:EuUi.Root).Transform($corner)
            if ($Side -eq 'Left' -or $Side -eq 'Right') { $at.X } else { $at.Y }
        }
        $ui = $global:EuUi
        foreach ($size in @(1040, 700), @(940, 620), @(1092, 566), @(910, 464)) {
            $script:window.Width = $size[0]
            $script:window.Height = $size[1]
            $ui.Mode = 'Gaming'
            Set-EuView -View tab -Tab Optimize
            Step-Ui
            $because = $size -join ' x '
            $ui.Short | Should -Be ($size[1] -lt 700)
            Get-Edge $ui.Ids['tweak|Debloat Windows'] Bottom | Should -BeLessOrEqual $ui.Root.ActualHeight -Because $because
            Get-Edge $ui.FootGo Bottom | Should -BeLessOrEqual $ui.Root.ActualHeight -Because $because
            # The left panel: the last choice ends above the count and the button.
            Get-Edge $ui.Ids['mode|Custom'] Bottom | Should -BeLessOrEqual (Get-Edge $ui.Foot Top) -Because $because
            # The title bar: the last tab ends before the window buttons.
            Get-Edge $ui.TabButtons['Guides'].Button Right | Should -BeLessOrEqual (Get-Edge $ui.MinButton Left) -Because $because

            # The longest list on the left, and the buttons under the first hardware check.
            Set-EuView -View tab -Tab Start
            Step-Ui
            $button = @(Get-Tree $ui.Page | Where-Object { $_ -is [Windows.Controls.Button] })[-1]
            Get-Edge $button Bottom | Should -BeLessOrEqual $ui.Root.ActualHeight -Because $because
            Get-Edge $ui.Ids["pick|$last"] Bottom | Should -BeLessOrEqual (Get-Edge $ui.Foot Top) -Because $because
            $ui.Side.Content.ScrollableHeight | Should -Be 0 -Because "$because has no scroll bar on the left"
        }
        $global:Eu.Windows = $before
        $script:window.Width = 1040
        $script:window.Height = 700
        Step-Ui
    }

    It 'asks what to do with files in OneDrive, and keeps it when you say so' {
        $global:EuUi.Mode = 'Gaming'
        Set-EuView -View tab -Tab Optimize
        Invoke-Click $global:EuUi.FootGo
        $all = (Get-EuReviewPicks).Apps.Count
        @(Get-ScreenText) -join ' ' | Should -Match 'You have files in it\. We move them'
        Invoke-ControlClick ('onedrive|I{0}ll do it first' -f [char]0x2019)
        $picks = Get-EuReviewPicks
        $picks.Apps.Count | Should -Be ($all - 1)
        $picks.Apps.name | Should -Not -Contain 'OneDrive'
        @(Get-ScreenText) -join ' ' | Should -Match 'OneDrive stays for now'
        Invoke-ControlClick 'onedrive|Move them for me'
        (Get-EuReviewPicks).Apps.Count | Should -Be $all
        Mock Get-EuOneDriveState { 'empty' }
        Invoke-Click $global:EuUi.FootBack
        Invoke-Click $global:EuUi.FootGo
        @(Get-ScreenText) -join ' ' | Should -Match 'nothing is lost'
        $global:EuUi.Ids.ContainsKey('onedrive|Move them for me') | Should -BeFalse
        Invoke-Click $global:EuUi.FootBack
        $global:EuUi.OneDriveState = ''
    }

    It 'swaps every color with the theme' {
        Set-EuView -View tab -Tab Start
        Set-EuTheme Light
        Step-Ui
        $global:EuUi.Root.Background.Color.ToString() | Should -Be '#FFFFFFFF'
        Set-EuTheme Dark
        Step-Ui
        $global:EuUi.Root.Background.Color.ToString() | Should -Be '#FF1B1D1E'
    }

    It 'shows the text of <_> word for word' -ForEach 'Start', 'Myths', 'Guides' {
        $tab = $_
        Invoke-ControlClick "tab|$tab"
        foreach ($item in @((Get-EuData 'content').$tab)) {
            Invoke-ControlClick "pick|$($item.name)"
            $text = @(Get-ScreenText)
            $expected = @($item.name, $item.caption) + @($item.steps) + @($item.buttons)
            if ($item.big) { $expected += $item.big }
            if ($item.note) { $expected += $item.note }
            if ($item.side) { $expected += $item.side }
            foreach ($line in @($expected | Where-Object { $_ })) { $text | Should -Contain $line }
        }
        $script:errors | Should -BeNullOrEmpty
    }
}

Describe 'Stop here' -Skip:(-not $script:onWindows) {
    BeforeAll {
        function New-EuRestorePoint { New-EuResult -Name 'Restore point' -Status failed -Group restore -Detail 'Test.' }
        Initialize-Eu -Preview
        $script:window = Open-TestWindow
    }
    AfterAll { Close-TestWindow }

    It 'changes nothing' {
        Invoke-ControlClick 'tab|Optimize'
        Invoke-Click $global:EuUi.FootGo
        Invoke-Click $global:EuUi.FootGo
        Wait-Ui { $global:EuUi.View -eq 'norestore' } -What 'the restore point question'
        # A second click on the button that started this must not mean "go on without one".
        $panel = @(Get-Tree $global:EuUi.SideEnd | Where-Object { $_ -is [Windows.Controls.Button] } | ForEach-Object { $_.Uid })
        $panel | Should -Be @('retry|Try again', 'stop|Stop here')
        Invoke-ControlClick 'stop|Stop here'
        Wait-Ui { $global:Eu.Job.State -eq 'stopped' -and $global:EuUi.View -eq 'tab' } -What 'the job to stop'
        @($global:Eu.Writes) | Should -BeNullOrEmpty
        $script:errors | Should -BeNullOrEmpty
    }
}

Describe 'After a cleanup' -Skip:(-not $script:onWindows) {
    BeforeAll {
        Initialize-Eu -Preview
        $script:window = Open-TestWindow
    }
    AfterAll { Close-TestWindow }

    It 'has nothing left to clean, so a second click on Done does nothing' {
        Set-EuView -View tab -Tab Cleanup
        $global:EuUi.FootGo.IsEnabled | Should -BeTrue
        $global:EuUi.Run = @{ Kind = 'clean'; Settings = 0; Undo = $false; Shown = 100.0 }
        Complete-EuRun
        $global:EuUi.View | Should -Be 'tab'
        $global:EuUi.FootGo.IsEnabled | Should -BeFalse
    }
}

Describe 'Using only the keyboard' -Skip:(-not $script:onWindows) {
    BeforeAll {
        function New-EuRestorePoint { New-EuResult -Name 'Restore point' -Status failed -Group restore -Detail 'Test.' }
        Initialize-Eu -Preview
        $script:window = Open-TestWindow
        [void]$script:window.Activate()
        [void]$script:window.Focus()

        # Goes in where Windows hands a key press to the window.
        function Send-Key([Windows.Input.Key]$Key) {
            $source = [Windows.PresentationSource]::FromVisual($script:window)
            foreach ($event in [Windows.Input.Keyboard]::KeyDownEvent, [Windows.Input.Keyboard]::KeyUpEvent) {
                $press = New-Object Windows.Input.KeyEventArgs ([Windows.Input.Keyboard]::PrimaryDevice, $source, 0, $Key)
                $press.RoutedEvent = $event
                [void][Windows.Input.InputManager]::Current.ProcessInput($press)
            }
        }
        # Presses Tab until the control has the focus, then Space.
        function Send-Press($Control, [string]$What) {
            for ($i = 0; $i -lt 80; $i++) {
                if ([object]::ReferenceEquals([Windows.Input.Keyboard]::FocusedElement, $Control)) {
                    Send-Key Space
                    Step-Ui
                    return
                }
                Send-Key Tab
            }
            throw "Tab never reached $What. The focus is on $([Windows.Input.Keyboard]::FocusedElement)."
        }
    }
    AfterAll { Close-TestWindow }

    It 'picks a tweak, reviews it, applies it and stops at the question' {
        Send-Press $global:EuUi.Ids['tab|Optimize'] 'the Optimize tab'
        $global:EuUi.Tab | Should -Be 'Optimize'
        Send-Press $global:EuUi.Ids['mode|Custom'] 'Custom'
        $global:EuUi.Mode | Should -Be 'Custom'
        Send-Press $global:EuUi.Ids['tweak|Mouse acceleration off'] 'a tweak'
        $global:EuUi.FootHead.Text | Should -Be '1 tweak picked'
        Send-Press $global:EuUi.FootGo 'the Review button'
        $global:EuUi.View | Should -Be 'review'
        $global:EuUi.FootHead.Text | Should -Be '1 setting to change'
        Send-Press $global:EuUi.FootGo 'the Apply button'
        Wait-Ui { $global:EuUi.View -eq 'norestore' } -What 'the restore point question'
        Send-Press $global:EuUi.Ids['stop|Stop here'] 'Stop here'
        Wait-Ui { $global:Eu.Job.State -eq 'stopped' -and $global:EuUi.View -eq 'tab' } -What 'the job to stop'
        $script:errors | Should -BeNullOrEmpty
    }
}

Describe 'Closing during a job' -Skip:(-not $script:onWindows) {
    BeforeAll {
        function Invoke-EuSlowWork { Start-Sleep -Milliseconds 1500; New-EuResult -Name 'slow' -Status done }
        Initialize-Eu -Preview
        $script:window = Open-TestWindow
    }
    AfterAll { Close-TestWindow }

    It 'asks first, and closes only when told to' {
        $work = New-EuWork -Name 'slow' -Group setting -Call 'Invoke-EuSlowWork'
        $plan = @{ Kind = 'apply'; Way = 'Apply'; Restart = $false; Steps = @(@{ Name = 'Changing settings'; Work = @($work, $work) }) }
        Start-EuRun -Plan $plan -Kind apply
        $script:window.Close()
        Step-Ui
        $script:window.IsVisible | Should -BeTrue
        $global:EuUi.Ask.Visibility | Should -Be 'Visible'
        Invoke-ControlClick 'keepopen|Keep it open'
        $global:EuUi.Ask.Visibility | Should -Be 'Collapsed'
        $global:Eu.Job.State | Should -Be 'running'

        $script:window.Close()
        Step-Ui
        Invoke-ControlClick 'closeafter|Close after this step'
        Wait-Ui { -not $script:window.IsVisible } -What 'the window to close'
        $global:Eu.Job.State | Should -Be 'stopped'
    }
}

Describe 'Opening and leaving' -Skip:(-not $script:onWindows) {
    It 'opens with Show-EuApp and cleans up when closed' {
        Initialize-Eu -Preview
        $closer = New-Object Windows.Threading.DispatcherTimer
        $closer.Interval = [TimeSpan]::FromSeconds(2)
        $closer.Add_Tick({ if ($global:EuUi -and $global:EuUi.Window.IsVisible) { $global:EuUi.Window.Close() } })
        $closer.Start()
        try { Show-EuApp } finally { $closer.Stop() }
        Get-Variable EuUi -Scope Global -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'leaves no state behind after Start-EzUtil' -Skip:($PSVersionTable.PSVersion.Major -ge 6) {
        Mock Test-EuAdmin { $true }
        Mock Show-EuApp { }
        Mock Restart-EuElevated { }
        Start-EzUtil
        Should -Invoke Show-EuApp -Times 1 -Exactly
        Get-Variable Eu -Scope Global -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }
}

Describe 'One tweak all the way through' -Tag 'Windows' -Skip:(-not $script:canChange) {
    BeforeAll {
        Initialize-Eu
        $script:mouse = Resolve-EuPath 'HKCU:\Control Panel\Mouse'
        $script:names = 'MouseSpeed', 'MouseThreshold1', 'MouseThreshold2'
        $script:before = Get-ItemProperty -LiteralPath $script:mouse
        # Windows Server has no System Restore, so it asks. Windows 11 makes the point.
        $script:server = (Get-CimInstance Win32_OperatingSystem).ProductType -ne 1
        $script:window = Open-TestWindow

        function Get-MouseValue {
            $now = Get-ItemProperty -LiteralPath $script:mouse
            foreach ($n in $script:names) { $now.$n }
        }
        # Review, Apply, and wait for Finished, answering the question if it comes.
        function Invoke-ReviewAndApply {
            Invoke-Click $global:EuUi.FootGo
            $global:EuUi.View | Should -Be 'review'
            Invoke-Click $global:EuUi.FootGo
            Wait-Ui { @('done', 'norestore') -contains $global:EuUi.View } -Seconds 180 -What 'Finished'
            if ($global:EuUi.View -eq 'norestore') {
                $script:server | Should -BeTrue -Because "Windows 11 should make a restore point: $($global:Eu.Job.Detail)"
                @(Get-ScreenText) | Should -Contain (ConvertTo-EuText "Windows couldn't make a restore point")
                Invoke-ControlClick 'continue|Continue anyway'
                Wait-Ui { $global:EuUi.View -eq 'done' } -Seconds 60 -What 'Finished after Continue anyway'
            }
            $failed = @($global:Eu.Job.Results | Where-Object { $_.Status -ne 'done' -and $_.Group -ne 'restore' })
            ($failed | ForEach-Object { "$($_.Name): $($_.Detail)" }) | Should -BeNullOrEmpty
            $script:errors | Should -BeNullOrEmpty
        }
    }
    AfterAll {
        foreach ($n in $script:names) {
            if ($null -ne $script:before.$n) { Set-ItemProperty -LiteralPath $script:mouse -Name $n -Value $script:before.$n }
        }
        Close-TestWindow
    }

    It 'turns mouse acceleration off' {
        Invoke-ControlClick 'tab|Optimize'
        Invoke-ControlClick 'mode|Custom'
        Invoke-ControlClick 'tweak|Mouse acceleration off'
        $global:EuUi.FootHead.Text | Should -Be '1 tweak picked'
        Invoke-ReviewAndApply
        @(Get-MouseValue) | Should -Be @('0', '0', '0')
    }

    It 'puts the Windows default back' {
        Invoke-ControlClick 'finish|Done'
        Invoke-ControlClick 'way|Windows default'
        Invoke-ControlClick 'tweak|Mouse acceleration'
        $global:EuUi.FootHead.Text | Should -Be '1 setting picked'
        Invoke-ReviewAndApply
        @(Get-MouseValue) | Should -Be @('1', '6', '10')
    }
}
