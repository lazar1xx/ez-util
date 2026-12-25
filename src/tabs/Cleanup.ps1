# The Cleanup tab: Quick clean, Deep clean and two Windows pages.

function Get-EuCleanPicks {
    $clean = (Get-EuData 'repairs').cleanup
    @($clean.quick) + @($clean.deep) | Where-Object { $global:EuUi.Clean[$_.id] }
}

function New-EuCleanList($Items) {
    New-EuList @(foreach ($i in @($Items)) {
            New-EuCheckRow -Content (New-EuRowWords $i.name $i.note) -Checked $global:EuUi.Clean[$i.id] -Do clean -Arg $i.id -Name $i.name
        })
}

function New-EuCleanupPage {
    $clean = (Get-EuData 'repairs').cleanup
    Set-EuSide -Title 'Cleanup' -Text 'Frees up space. Your Downloads and personal files are never touched.'
    $open = New-EuList @(foreach ($o in @($clean.open)) {
            $b = New-EuButton -Text $o.button -Style EuSecond -Do open -Arg (@($o.how)[0]) -Name ($o.button + ': ' + $o.name) -Height 36
            $b.MinWidth = 84
            New-EuPlainRow (New-EuRowWords $o.name $o.note $b -NameWidth 236)
        })
    New-EuPage -Children @(
        (New-EuSection 'Quick clean' 'Safe to run any time' (New-EuCleanList $clean.quick)),
        (New-EuSection 'Deep clean' 'For slow or full PCs. This can take a while' (New-EuCleanList $clean.deep)),
        (New-EuSection 'By hand' 'These open a Windows page' $open)
    )
}
