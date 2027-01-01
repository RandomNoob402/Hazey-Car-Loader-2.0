# The window of Hazey Car Loader. What it looks like is in window.xaml and card.xaml, all work on files is done in loader.ps1.
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Windows.Forms

# Reads the look of the window from a file.
function Xaml($n) {
    [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $here $n)))
}

$w=Xaml 'window.xaml'
foreach($n in 'Standalone','Replacers','Stream','Find','Setup','Root','Dot','Status','AllOff','Add','Banner','BannerTitle','BannerText','BannerBtn','Scroll','Cars','Empty','EmptyTitle','EmptyText','EmptyBtn','Folder','FolderText','More','Drop','Toast','ToastText','Ask','AskTitle','AskText','AskNo','AskYes') {
    Set-Variable "ui$n" $w.FindName($n) -Scope Script
}

$script:Check=$null
$script:Result=$null
$script:Dirty=$false
$script:Running=$false
$script:Cards=@{}
$script:VolumeWish=@{}
$script:Yes=$null
$script:BannerDo=$null
$script:Back=$null

function Color($k){ $w.FindResource($k) }

# Shows or hides a part of the window.
function Show($e,[bool]$on) {
    $e.Visibility=if($on){'Visible'} else{'Collapsed'}
}

# Slowly shows or hides something.
function Fade($e,$to,$ms) {
    $e.BeginAnimation([Windows.UIElement]::OpacityProperty,(New-Object Windows.Media.Animation.DoubleAnimation($to,(New-Object Windows.Duration([TimeSpan]::FromMilliseconds($ms))))))
}

# A short message at the bottom.
function Toast($t) {
    $uiToastText.Text=$t
    Fade $uiToast 1 140
    $toastEnd.Stop()
    $toastEnd.Start()
}

$toastEnd=New-Object Windows.Threading.DispatcherTimer -Property @{
    Interval=[TimeSpan]::FromSeconds(3)
}

$toastEnd.Add_Tick({ $toastEnd.Stop(); Fade $uiToast 0 300 })
# one question or message at a time, inside the window
function Ask($title,$text,$yes,$do,[bool]$danger=$false) {
    $script:Yes=$do
    $script:Back=[Windows.Input.Keyboard]::FocusedElement
    $uiAskTitle.Text=$title
    $uiAskText.Text=$text
    $uiAskYes.Content=$yes
    Show $uiAskNo ([bool]$do)
    $uiAskYes.Background=New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($(if($danger) {
        '#C93B4B'
    } else{'#2F6FED'})))
    $uiAsk.Opacity=0
    Show $uiAsk $true
    Fade $uiAsk 1 130
    $null=$(if($do){$uiAskNo} else{$uiAskYes}).Focus()
}

# Closes the question and goes back to where you were.
function CloseAsk {
    Show $uiAsk $false
    if($script:Back){ $null=$script:Back.Focus() }
}

$uiAskNo.Add_Click({ CloseAsk })
$uiAskYes.Add_Click({
    $d=$script:Yes
    $script:Yes=$null
    CloseAsk
    if($d){ Try-Do $d }
})
$w.Add_PreviewKeyDown({
    if($_.Key -eq 'Escape' -and $uiAsk.Visibility -eq 'Visible'){ $_.Handled=$true; CloseAsk }
})

# Does something, draws the window again, and shows what went wrong if it failed.
function Try-Do($do) {
    [Windows.Input.Mouse]::OverrideCursor='Wait'
    $e=$null
    try{ & $do } catch{ $e=Friendly $_ }
    [Windows.Input.Mouse]::OverrideCursor=$null
    try{ Refresh } catch{}
    Draw
    if($e){ Ask 'That did not work' $e 'OK' $null }
}

# ---- the check runs in the background after every change
# Starts the check if a car is on.
function RunCheck {
    if(!$script:Mods -or (GameRuns)){ return }
    if($script:Check){ $script:Dirty=$true; return }
    if(@($script:Cars | Where-Object On)) {
        try{ $script:Check=StartCheck } catch {
            $script:Result=[pscustomobject]@{
                Ok=$false
                NoGame=$false
                Text="hazeybuild.exe could not be started. A virus scanner may have stopped it. $(Friendly $_)"
                Cars=@{}
            }
        }
    } else{ $script:Result=$null }
}

function Look {
    # the timer: is the game open, is the check ready
    $r=GameRuns
    $draw=$r -ne $script:Running
    $script:Running=$r
    if($script:Check -and $script:Check.Process.HasExited) {
        $k=$script:Check
        $script:Check=$null
        try{ $script:Result=EndCheck $k } catch {
            $script:Result=[pscustomobject]@{
                Ok=$false
                NoGame=$false
                Text=(Friendly $_)
                Cars=@{}
            }
        }
        # the game is already known from the Replacers page: use that one, and ask only if it does not work
        if($script:Result.NoGame -and !$script:Tried -and (Get-ReplacementGame)) {
            $script:Tried=$true
            try{ SetGame (Get-ReplacementGame); $script:Dirty=$true } catch{}
        }
        if($script:Dirty){ $script:Dirty=$false; RunCheck }
        $draw=$true
    }
    if($draw){ Draw }
}

$timer=New-Object Windows.Threading.DispatcherTimer -Property @{
    Interval=[TimeSpan]::FromMilliseconds(700)
}

$timer.Add_Tick({ Look })

# ---- drawing
# Loads a photo.
function Picture($f) {
    $m=New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($f))
    $i=New-Object Windows.Media.Imaging.BitmapImage
    $i.BeginInit()
    $i.CacheOption='OnLoad'
    $i.DecodePixelWidth=880
    $i.StreamSource=$m
    $i.EndInit()
    $i.Freeze()
    New-Object Windows.Media.ImageBrush -Property @{ImageSource=$i;Stretch='UniformToFill'}
}

# Saves the chosen volumes.
function SaveVolumes {
    $volumeTimer.Stop()
    $wish=$script:VolumeWish
    $script:VolumeWish=@{}
    if(!$wish.Count){ return }
    Try-Do {
        foreach($id in @($wish.Keys)){ SetVolume (GetCar $id) $wish[$id] }
        RunCheck
    }
}
$volumeTimer=New-Object Windows.Threading.DispatcherTimer -Property @{
    Interval=[TimeSpan]::FromMilliseconds(600)
}
$volumeTimer.Add_Tick({ SaveVolumes })
$w.Add_Closing({ SaveVolumes })

# Makes the card of one car: photo, switch and buttons.
function NewCard($c) {
    $e=Xaml 'card.xaml'
    $o=@{Root=$e;Off=$false}
    foreach($n in 'Photo','NoPhoto','Name','Sub','Switch','State','Copy','Menu','Audio','VolumeRow','Volume','VolumeText') {
        $o[$n]=$e.FindName($n)
    }
    $o.Switch.Style=Color 'Switch'
    $o.Copy.Style=Color 'Small'
    $o.Menu.Style=Color 'Small'
    foreach($n in 'Switch','Copy','Menu','Audio','Volume'){ $o[$n].Tag=$c.Id }
    if($c.Picture) {
        try{ $o.Photo.Background=Picture $c.Picture } catch{ Show $o.NoPhoto $true }
    } else{ Show $o.NoPhoto $true }
    if($c.IsReplacement){Wire-Replacement $o $c;return $o}
    if($c.IsStream){Wire-Stream $o $c;return $o}
    $o.Switch.Add_Checked({
        if(!$script:Drawing){ Toggle $this.Tag $true }
    })
    $o.Switch.Add_Unchecked({
        if(!$script:Drawing){ Toggle $this.Tag $false }
    })
    $o.Audio.Add_Click({
        $script:AudioPick=$this.Tag
        $script:AudioValue=[bool]$this.IsChecked
        Try-Do {
            ChooseAudio $script:AudioPick $script:AudioValue
            if((GetCar $script:AudioPick).Native){ RunCheck }
        }
    })
    $o.Volume.Add_ValueChanged({
        $script:Cards[$this.Tag].VolumeText.Text="$([int]$this.Value)%"
        if($script:Drawing){ return }
        # wait until the slider stands still, then make the cars ready once
        $script:VolumeWish[$this.Tag]=[int]$this.Value
        $volumeTimer.Stop()
        $volumeTimer.Start()
    })
    $o.Copy.Add_Click({
        $x=GetCar $this.Tag
        try{ [Windows.Clipboard]::SetText($x.Model); Toast "Copied: $($x.Model)" } catch {
            Toast $x.Model
        }
    })
    $m=New-Object Windows.Controls.ContextMenu -Property @{
        Placement='Bottom'
        PlacementTarget=$o.Menu
    }
    foreach($i in @('Credits',{
        $x=GetCar $this.Tag
        Ask $x.Name $(if($x.Info){[IO.File]::ReadAllText($x.Info).Trim()} else {
            'There are no credits in this car.'
        }) 'Close' $null
    }),@('Open folder',{ Start-Process explorer.exe "`"$((GetCar $this.Tag).Dir)`"" }),@('Remove car...',{
        $script:Pick=$this.Tag
        $x=GetCar $script:Pick
        Ask "Remove the $($x.Name)?" "The car goes to the recycle bin.`n`nDo you own this car in the game? Sell it there and save first. A save with a car that is gone can end on a black screen." 'Remove car' {
            RemoveCar $script:Pick
            Toast 'Car removed'
            RunCheck
        } $true
    })) {
        $k=New-Object Windows.Controls.MenuItem -Property @{Header=$i[0];Tag=$c.Id}
        $k.Add_Click($i[1])
        $null=$m.Items.Add($k)
    }
    $o.Menu.ContextMenu=$m
    $o.Menu.Add_Click({ $this.ContextMenu.IsOpen=$true })
    $o
}

# With many cars there is a search box: only cards with that text stay.
function FilterCards {
    $many=$script:Cards.Count -gt 6
    if(!$many -and $uiFind.Text){ $uiFind.Text='' }
    Show $uiFind $many
    $t=$uiFind.Text.Trim()
    foreach($o in $script:Cards.Values){ Show $o.Root (!$t -or "$($o.Name.Text) $($o.Sub.Text) $($o.Root.Tag)".IndexOf($t,[StringComparison]::OrdinalIgnoreCase) -ge 0) }
}
$uiFind.Add_TextChanged({ FilterCards })

# Puts the current state in the window, and keeps the search.
function Draw { DrawPage; FilterCards }

# Puts the current state in the window: texts, colours, and the one message that matters most.
function DrawPage {
    $now=if($script:RepView){$uiReplacers}elseif($script:StreamView){$uiStream}else{$uiStandalone}
    foreach($btn in $uiStandalone,$uiReplacers,$uiStream){ $btn.Style=if($btn -eq $now){Color 'Main'}else{Color 'Btn'} }
    if($script:StreamView){ Draw-StreamPage; return }
    if($script:RepView){
        try{Draw-ReplacementPage}catch{
            $script:Key="[error]"
            $uiCars.Children.Clear()
            Show $uiBanner $false;Show $uiScroll $false;Show $uiEmpty $true
            $uiEmptyTitle.Text='Check the game folder';$uiEmptyText.Text=Friendly $_
            Show $uiEmptyBtn $false;Show $uiAllOff $false
            $uiFolderText.Text='Find the game again'
        }
        return
    }
    Show $uiEmptyBtn $true
    $script:ViseIssue=if($script:Base -and ($script:Cars|Where-Object {$_.HasAudio -and !$_.Native})){ViseProblem}else{''}
    $n=@($script:Cars | Where-Object On).Count
    $busy=[bool]$script:Check
    $r=$script:Result
    $other=@(OtherLoaders)
    $lock=$script:Running -or !$script:Mods
    $key=($script:Cars | ForEach-Object { "$($_.Id)|$($_.Name)|$($_.Version)|$($_.Picture)" }) -join ';'
    if($key -ne $script:Key) {
        $script:Key=$key
        $script:Cards=@{}
        $uiCars.Children.Clear()
        foreach($c in $script:Cars) {
            $o=NewCard $c
            $script:Cards[$c.Id]=$o
            $null=$uiCars.Children.Add($o.Root)
        }
        Fit
    }
    foreach($c in $script:Cars) {
        $o=$script:Cards[$c.Id]
        $o.Name.Text=$c.Name
        $o.Sub.Text=(@($c.Sub,$(if($c.Donor){"drives like the $($c.Donor)"}),$(if($c.Version) {
            "version $($c.Version)"
        })) | Where-Object { $_ }) -join '  |  '
        $script:Drawing=$true
        $o.Switch.IsChecked=$c.On
        $o.Audio.IsChecked=$c.AudioWanted
        $o.Audio.IsEnabled=!$lock -and ($c.HasAudio -or $c.Native)
        $o.Audio.ToolTip=$c.AudioNote
        $o.Audio.Opacity=if($o.Audio.IsEnabled){1.0}else{0.52}
        Show $o.VolumeRow $c.Native
        if($c.Native -and !$script:VolumeWish.ContainsKey($c.Id)){ $o.Volume.Value=$c.Volume; $o.VolumeText.Text="$($c.Volume)%" }
        $o.VolumeRow.IsEnabled=!$lock -and $c.NativeOn
        $o.VolumeRow.Opacity=if($o.VolumeRow.IsEnabled){1.0}else{0.52}
        $o.Audio.IsChecked=$c.AudioWanted -or $c.NativeOn
        $o.Audio.Content=if($c.Native){'Custom sound (in the game, no VISE needed)'}elseif(!$c.HasAudio){'Custom sound (not included)'}else{'Custom sound (VISE)'}
        $script:Drawing=$false
        $o.Switch.IsEnabled=!$lock -and (!$c.Broken -or $c.On)
        [Windows.Automation.AutomationProperties]::SetName($o.Switch,"$($c.Name), on or off")
        [Windows.Automation.AutomationProperties]::SetName($o.Copy,"Copy spawn code of $($c.Name)")
        [Windows.Automation.AutomationProperties]::SetName($o.Menu,"More for $($c.Name)")
        $s=if($c.Broken){ $c.Broken,'Bad' } elseif(!$c.On){ 'Off','Soft' } elseif($other) {
            'Waiting: another car loader is in the way','Warn'
        } elseif($busy){ 'Getting ready for the game...','Soft' } elseif($r -and $r.Cars.ContainsKey($c.Id)) {
            $r.Cars[$c.Id],$(if($r.Ok){'Warn'} else{'Bad'})
        } elseif($r -and !$r.Ok){ 'On, but not ready yet. See the message above.','Warn' } elseif($r) {
            'On and ready to spawn','Good'
        } else{ 'On','Good' }
        $o.State.Text=$s[0]
        if($c.AudioWanted -and $c.On -and ($script:ViseIssue -or !$c.AudioOn)){
            $reason=if($script:ViseIssue){$script:ViseIssue}else{'Reopen the loader with the game closed.'}
            $o.State.Text+=" - Sound pending. $reason"
        }
        $o.State.Foreground=Color $s[1]
        Show $o.Copy ([bool]$c.Model)
        $o.Copy.ToolTip="For Menyoo and other trainers: $($c.Model)"
        Fade $o.Photo $(if($c.On){1} else{0.42}) 180
        $o.Menu.ContextMenu.Items[2].IsEnabled=!$lock
    }
    # the one thing that needs attention first
    $b=$null
    if($script:Running) {
        $b=@('The game or launcher is open','Close it to turn cars on or off. This page unlocks by itself.',$null,$null)
    }
    elseif($other) {
        $b=@("Another car loader is on: $($other -join ', ')",'Two loaders do not work together. Turn that one off here. Its cars can stay, this app loads them too.','Turn it off',{
            OtherOff
            Toast 'Other loader is off'
            RunCheck
        })
    }
    elseif($n -and $r -and $r.NoGame) {
        $b=@('Where is your game?','Click the file levels.rpf of your game, or pick the folder it is in. You only do this once.','Find game',{
            PickGame
        })
    }
    elseif($n -and $r -and !$r.Ok) {
        $b=@('The cars could not be made ready',$r.Text,'Try again',{
            $script:Result=$null
            if(@($script:Cars | Where-Object On)){ PutLoader }
            RunCheck
        })
    }
    elseif($n -and $r -and @($r.Left).Count) {
        $b=@("Cars left out: $(@($r.Left).Count)",'The reason is on its card. Your other cars work.',$null,$null)
    }
    elseif($n -and $script:Last) {
        $b=@('Last time the cars did not get into the game',"$($script:Last)`nStill stuck? Copy the report and send it to me.",'Copy report',{
            [Windows.Clipboard]::SetText((Report))
            Toast 'Report copied. Paste it in your message.'
        })
    }
    elseif($script:Notes) {
        $b=@('A zip in the "cars" folder was skipped',($script:Notes -join "`n"),'OK',{
            $script:Notes=@()
        })
    }
    if($b) {
        $uiBannerTitle.Text=$b[0]
        $uiBannerText.Text=$b[1]
        $script:BannerDo=$b[3]
        $uiBannerBtn.Content=$b[2]
        Show $uiBannerBtn ([bool]$b[2])
    }
    Show $uiBanner ([bool]$b)
    $none=!$script:Mods -or !$script:Cars
    Show $uiEmpty $none
    Show $uiScroll (!$none)
    if(!$script:Mods) {
        $uiEmptyTitle.Text='First, find your launcher'
        $uiEmptyText.Text='Pick the launcher folder containing bin-test, larp.exe or vodka.exe. The cars go in its "mods" folder. The files of the game are not changed.'
        $uiEmptyBtn.Content='Find launcher'
    }
    elseif(!$script:Cars) {
        $uiEmptyTitle.Text='Add your first car'
        $uiEmptyText.Text='Drag a car into this window, or pick it. A zip, .rar, .7z or an unpacked folder are all fine.'
        $uiEmptyBtn.Content='Add car'
    }
    $t=if(!$script:Mods){ 'Not set up yet','Soft' } elseif($busy) {
        'Getting your cars ready...','Warn'
    } elseif($n -and $b){ 'Needs your attention','Warn' } elseif($n) {
        "$n of $($script:Cars.Count) on. You can start the game.",'Good'
    } elseif($script:Cars){ 'All cars are off','Soft' } else{ 'No cars yet','Soft' }
    if($script:Running){ $t='Game is open','Warn' }
    $uiStatus.Text=$t[0]
    $uiDot.Fill=Color $t[1]
    Show $uiAllOff ($n -gt 0)
    $uiAllOff.IsEnabled=!$lock
    Show $uiAdd (!$none)
    $uiAdd.IsEnabled=!$lock
    $uiEmptyBtn.IsEnabled=!$script:Running
    $uiFolderText.Text=if($script:Mods) {
        "Launcher: $(if($Scene){'C:\Games\LARP'}else{$script:Base})"
    } else{ 'No launcher folder yet' }
    $uiFolder.IsEnabled=!$script:Running
    $uiFolder.ToolTip='Find your launcher'
    if(!$script:Mods){$uiEmptyText.Text=if($script:StartNote){$script:StartNote}else{'Click the program of your launcher (larp.exe, vodka.exe), or pick its folder. For cars that replace one of the game, switch to Replacers above.'}}
}

# How many cards fit next to each other?
function Fit {
    $a=$uiScroll.ActualWidth-28-12
    if($a -lt 200){ return }
    $k=[Math]::Max(1,[Math]::Min(4,[Math]::Floor($a/390)))
    $x=[Math]::Floor($a/$k)-16
    foreach($o in $script:Cards.Values) {
        $o.Root.Width=$x
        $o.Photo.Height=[Math]::Floor($x*$(if($k -eq 1){0.44} else{0.52}))
    }
}

$uiScroll.Add_SizeChanged({ Fit })

# ---- what the buttons do
# The switch of a car. Turning off asks first.
function Toggle($id,[bool]$on) {
    $script:Pick=$id
    $c=GetCar $id
    if($on) {
        Try-Do { TurnOn $script:Pick; RunCheck }
    }
    else {
        $script:Drawing=$true
        $script:Cards[$id].Switch.IsChecked=$true
        $script:Drawing=$false
        Ask "Turn the $($c.Name) off?" "Do you own this car in the game? Sell it there and save first, or leave it on. A save with a car that is gone can end on a black screen.`n`nOnly spawned it with a trainer? Then you can turn it off." 'Turn off' {
            TurnOff $script:Pick
            RunCheck
        }
    }
}

# The folder window of Windows.
function PickFolder($t) {
    $d=New-Object Windows.Forms.FolderBrowserDialog -Property @{
        Description=$t
        ShowNewFolderButton=$false
    }
    if($d.ShowDialog() -eq 'OK'){ $d.SelectedPath }
}

# One window for both ways: click the file, or open the folder it is in and click Open right away.
# Some people could not get the right folder with only a folder window.
$script:ThisFolder='Use this folder'
function PickPlace($title,$filter,$start,[bool]$links=$false) {
    $d=New-Object Windows.Forms.OpenFileDialog -Property @{
        Title=$title
        Filter=$filter
        FileName=$script:ThisFolder
        CheckFileExists=$false
        CheckPathExists=$true
        ValidateNames=$false
        DereferenceLinks=$links
        RestoreDirectory=$true
    }
    if($start -and (Exists $start)){ $d.InitialDirectory=$start }
    if($d.ShowDialog() -eq 'OK'){ Picked $d.FileName }
}

# What was picked: the file itself, or the folder when no real file was clicked.
function Picked($p) {
    if([IO.File]::Exists($p) -or [IO.Directory]::Exists($p)){ return $p }
    $up=[IO.Path]::GetDirectoryName($p)
    if($up -and [IO.Directory]::Exists($up)){ $up } else{ $p }
}

# Pick the launcher: its program or its folder.
function PickLauncher {
    $p=PickPlace 'Launcher: click larp.exe or vodka.exe, or open its folder and click Open' 'Launcher (*.exe)|*.exe' $script:Base $true
    if($p) {
        $script:New=$(if([IO.File]::Exists($p)){ Split-Path $p -Parent } else{ $p })
        Try-Do { SetLauncher $script:New; Start-Up }
    }
}

# Pick the game: a file of it or its folder.
function AskGame($main) {
    $p=PickPlace 'Game: click levels.rpf, or open the game folder and click Open' 'Game files (levels.rpf, game_scarlett_master.exe)|levels.rpf;packs.rpf;game_scarlett_master.exe' (Get-ReplacementGame)
    if($p){ UseGame $p $main }
}
function PickGame {
    AskGame 'Standalone'
    RunCheck
}

# Adds zips and turns new cars on.
function AddFiles($l) {
    $script:New=@($l)
    Try-Do {
        $d=@()
        $bad=@()
        foreach($f in $script:New) {
            try {
                foreach($x in AddAny $f) {
                    $d+=$x
                    ShowPage $x.Kind
                    if($x.Wait){ $bad+="$($x.Name): $($x.Wait)" }
                    if($x.Updated){ continue }
                    if($x.Kind -eq 'Standalone'){ TurnOn $x.Id }
                    if($x.Kind -eq 'Stream'){ Set-StreamCar $x.Id $true }
                }
            } catch{ $bad+="$(Split-Path $f -Leaf): $(Friendly $_)" }
        }
        $script:Key=''
        RunCheck
        if($d.Count -eq 1){ Toast "$($d[0].Name) $(if($d[0].Updated){'updated'}else{'added'})" } elseif($d) {
            Toast "$($d.Count) cars added"
        }
        if($bad){ throw ($bad -join "`n`n") }
    }
}

# Pick car zips.
function PickCars {
    $d=New-Object Windows.Forms.OpenFileDialog -Property @{
        Title='Pick one or more cars'
        Multiselect=$true
        Filter='Cars (*.zip;*.rar;*.7z)|*.zip;*.rar;*.7z'
    }
    if($d.ShowDialog() -eq 'OK'){ AddFiles $d.FileNames }
}

# What happens when the app opens.
function Start-Up {
    $script:Result=$null
    Refresh
    GuessGame
    ImportFolder
    Refresh
    try{ Sync-ReplacementSound } catch{ $script:Notes+="Sound: $(Friendly $_)" }
    UpdateLoader
    if(!(GameRuns)){
        foreach($car in @($script:Cars|Where-Object {$_.On -and $_.AudioWanted -and !$_.AudioOn})){
            try{EnablePack $car.Id}catch{$script:Notes+="Sound $($car.Id) - $(Friendly $_)"}
        }
        Refresh
    }
    $script:Last=LastProblem
    RunCheck
}

$uiBannerBtn.Add_Click({
    if($script:BannerDo){ Try-Do $script:BannerDo }
})
$uiAdd.Add_Click({ PickCars })
$uiFolder.Add_Click({ if($script:RepView){Pick-ReplacementFolder}else{PickLauncher} })
$uiEmptyBtn.Add_Click({
    if($script:RepView -or $script:Mods){ PickCars } else{ PickLauncher }
})
$uiAllOff.Add_Click({
    if($script:RepView){
        Ask 'Restore original cars?' 'All enabled replacements in this game will be turned off.' 'Restore' {
            foreach($item in @(Read-Replacements|Where-Object {$_.State -in 'on','part'})){Switch-Replacement $item.Id $false}
        } $true
        return
    }
    if($script:StreamView){
        Ask 'Turn all VISE cars off?' 'Do you own one of these cars in the game? Sell it there and save first.' 'Turn all off' {
            foreach($c in @(Read-StreamCars | Where-Object On)){ Set-StreamCar $c.Id $false }
        }
        return
    }
    Ask 'Turn all cars off?' "Do you own one of these cars in the game? Sell it there and save first, or leave it on. A save with a car that is gone can end on a black screen." 'Turn all off' {
        foreach($c in @($script:Cars | Where-Object On)){ TurnOff $c.Id }
        RunCheck
    }
})
$menu=New-Object Windows.Controls.ContextMenu -Property @{Placement='Top';PlacementTarget=$uiMore}
foreach($i in @('Copy report for help',{
    Try-Do {
        [Windows.Clipboard]::SetText((Report))
        Toast 'Report copied. Paste it in your message.'
    }
}),@('Check cars again',{
    Try-Do { $script:Result=$null; RunCheck }
}),@('Open mods folder',{
    if($script:Mods -and (Exists $script:Mods)){ Start-Process explorer.exe "`"$($script:Mods)`"" }
}),@('Find game...',{
    Try-Do { PickGame }
}),@('How do I spawn a car?',{
    Ask 'Spawn a car' "VISE Menu: the vehicle spawner has a block INSTALLED ADD-ONS at the top. Not there? Click Refresh Installed Add-ons.`n`nViceMenu (ViceHook 0.35 or newer): Spawn, Vehicles, Add-on cars.`n`nMenyoo: run the script hazey_ + the name of the car, in its list of scripts.`n`nOther trainers: click `"Copy spawn code`" on the car and paste it where you type a vehicle.`n`nCars use the donor sound unless Custom sound is checked." 'Close' $null
}),@('Remove the loader...',{
    Ask 'Remove the loader?' 'This takes hazeyloader out of your launcher. Turn all cars off first. The cars stay in the mods folder, but they no longer load.' 'Remove loader' {
        RemoveLoader
        Toast 'Loader removed'
    } $true
}),@('Read the code on GitHub',{
    Start-Process 'https://github.com/RandomNoob402/Hazey-Car-Loader'
})) {
    $k=New-Object Windows.Controls.MenuItem -Property @{Header=$i[0]}
    $k.Add_Click($i[1])
    $null=$menu.Items.Add($k)
}

$uiMore.ContextMenu=$menu
$uiMore.Add_Click({
    $on=[bool]$script:Mods
    foreach($i in 1,2,3,5){ $menu.Items[$i].IsEnabled=$on -and ($i -eq 2 -or !$script:Running) }
    $menu.IsOpen=$true
})
$w.Add_DragEnter({
    if($_.Data.GetDataPresent('FileDrop') -and !$script:Running) {
        Show $uiDrop $true
    }
})
$w.Add_DragLeave({ Show $uiDrop $false })
$w.Add_DragOver({
    $_.Effects=if($_.Data.GetDataPresent('FileDrop') -and !$script:Running) {
        'Copy'
    } else{'None'}
    $_.Handled=$true
})
$w.Add_Drop({
    Show $uiDrop $false
    if($_.Data.GetDataPresent('FileDrop') -and !$script:Running) {
        AddFiles $_.Data.GetData('FileDrop')
    }
})
$w.Add_SourceInitialized({
    try {
        Add-Type -Namespace Hazey -Name Dwm -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(System.IntPtr h,int a,ref int v,int s);'
        $v=1
        $null=[Hazey.Dwm]::DwmSetWindowAttribute((New-Object Windows.Interop.WindowInteropHelper $w).Handle,20,[ref]$v,4)
    } catch{}
})  # dark title bar
$w.Add_ContentRendered({
    if($w.WindowState -eq "Minimized"){ $w.WindowState="Normal" }
    $null=$w.Activate()
    $timer.Start()
})
$w.Add_Closed({ $timer.Stop(); $toastEnd.Stop() })

. (Join-Path $here 'tabs.ps1')
$script:Running=GameRuns
if($Launcher){ SetLauncher $Launcher $false } else{ StartFolder }
if($script:Mods) {
    Try-Do { Start-Up }
} else{
    ImportFolder
    $script:RepView=[bool](Get-ReplacementGame) -or [bool](Get-ChildItem "$here\replacers" -Filter car.dat -Recurse -ErrorAction SilentlyContinue)
    Draw
}
if($Scene){ . (Join-Path $top 'test\scene.ps1') }  # only for tests: makes a picture of the window
$null=$w.ShowDialog()
