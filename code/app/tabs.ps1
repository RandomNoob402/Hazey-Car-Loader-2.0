# The three pages: Standalone, Replacers and VISE cars.
$script:RepView=$false
$script:StreamView=$false
function ShowPage($n){$script:RepView=$n -eq 'Replacer';$script:StreamView=$n -eq 'Stream';$script:Key=''}
function Pick-ReplacementFolder { Try-Do { AskGame 'Replacer' } }
function Switch-Replacement($id,$on){
 if(GameRuns){throw 'Close the game and launcher first.'}
 $audio=$script:Mods -and ("rep-$id" -in (SoundIndex).ids)
 if(!$on -and $audio){Set-ReplacementSound $id $false}
 try{Set-Replacement $id $on}
 catch{
  if(!$on -and $audio){Set-ReplacementSound $id $true}
  throw
 }
}
# What the last change has to say, such as "the original car is back".
function Hint{
 $h=Get-ReplacementHint
 if($h){$script:Later=$h}
}
function Wire-Replacement($o,$c){
 $o.Switch.Add_Click({
    $script:RepPick=$this.Tag
    $script:RepOn=[bool]$this.IsChecked
    $this.IsChecked=!$script:RepOn
    $car=$script:RepItems[$script:RepPick]
    $action=if($script:RepOn){'Enable'}else{'Disable'}
    Ask "$action $($car.Name)?" "This changes the game files for $($car.Auto). The loader checks the game version and backup first." $action {
      Switch-Replacement $script:RepPick $script:RepOn
      Hint
    }
 })
 $o.Audio.Add_Click({
    $script:RepPick=$this.Tag
    $script:RepAudio=[bool]$this.IsChecked
    Try-Do {Set-ReplacementSound $script:RepPick $script:RepAudio}
 })
 $o.Copy.Add_Click({
    $code=$script:RepItems[$this.Tag].Spawn
    [Windows.Clipboard]::SetText($code)
    Toast "Copied $code"
 })
 $ctx=New-Object Windows.Controls.ContextMenu
 foreach($entry in @('Credits',{
    $car=$script:RepItems[$this.Tag]
    $file=Join-Path $car.Folder 'info.txt'
    $text=if(Exists $file){[io.file]::ReadAllText($file)}else{'No credits included.'}
    Ask $car.Name $text 'Close' $null
 }),@('Open folder',{
    Start-Process explorer.exe ('"'+$script:RepItems[$this.Tag].Folder+'"')
 }),@('Import previous backup...',{
    $script:RepPick=$this.Tag
    $dialog=New-Object Windows.Forms.OpenFileDialog
    if($dialog.ShowDialog() -eq 'OK'){
        $script:OldPath=$dialog.FileName
        Try-Do {Import-OriginalBackup $script:RepPick $script:OldPath}
    }
 }),@('Update replacement',{
    $script:RepPick=$this.Tag
    Ask 'Update this car?' 'This puts the newer version in the game files.' 'Update' {
        Renew-Replacement $script:RepPick
        Hint
    }
 }),@('Remove from list...',{
    $script:RepPick=$this.Tag
    Ask "Remove the $($script:RepItems[$script:RepPick].Name)?" 'The car goes to the recycle bin. The original car of the game and its backup stay as they are.' 'Remove car' {
        Remove-ReplacementCar $script:RepPick
        Toast 'Car removed'
    } $true
 })){
    $item=New-Object Windows.Controls.MenuItem -Property @{Header=$entry[0];Tag=$c.Id}
    $item.Add_Click($entry[1]);$null=$ctx.Items.Add($item)
 }
 $ctx.Items[2].IsEnabled=!$script:Running -and [bool](Get-ReplacementGame)
 $ctx.Items[3].IsEnabled=!$script:Running -and [bool]$c.Newer
 $ctx.Items[4].IsEnabled=!$script:Running -and $c.State -eq 'off'
 $o.Menu.ContextMenu=$ctx
 $o.Menu.Add_Click({$this.ContextMenu.IsOpen=$true})
}
function Draw-ReplacementPage {
 $script:Key='[rep]'
 $script:Cards=@{};$script:RepItems=@{}
 $uiCars.Children.Clear()
 $game=Get-ReplacementGame
 $items=@(Read-Replacements)
 $ids=@(if($script:Mods){(SoundIndex).ids})
 $enabled=0
 $busy=$script:Running
 $half=Test-Recovery
 $over=Get-Overlays
 $covered=@()
 $uiEmptyBtn.Tag=$null
 $uiFolder.ToolTip='Click to pick levels.rpf of your game, or its folder'
 $uiFolderText.Text=if($game){"Game: $game"}else{'Find your game'}
 $uiFolder.IsEnabled=!$busy
 $uiAdd.IsEnabled=!$busy
 $uiEmptyBtn.IsEnabled=!$busy
 $uiEmptyBtn.Content='Add car'
 $uiEmptyTitle.Text='Add a replacement'
 $uiEmptyText.Text='Drop a car zip here or choose a file. You can also put both types of zip in the cars folder.'
 Show $uiEmptyBtn $true
 Show $uiAdd ([bool]$items);Show $uiScroll ([bool]$items);Show $uiEmpty (!$items)
 foreach($car in $items){
    $id=$car.Id
    $script:RepItems[$id]=$car
    $picture=Join-Path $car.Folder 'preview.jpg'
    $o=NewCard @{Id=$id;IsReplacement=$true;Picture=$picture;State=$car.State;Newer=$car.Newer}
    $script:Cards[$id]=$o
    $null=$uiCars.Children.Add($o.Root)
    $o.Name.Text=$car.Name
    $o.Sub.Text="Replaces $($car.Auto)  |  $($car.Spawn)"
    $on=$car.State -in 'on','part'
    if($on){$enabled++}
    $o.Switch.IsChecked=$on
    $o.Switch.IsEnabled=!$busy -and $game -and !$half -and $car.State -ne 'other'
    $o.State.Text=switch($car.State){'on'{'On'} 'part'{'Incomplete installation'} 'other'{'Another mod changes this car'} default{'Off'}}
    if($car.Newer){$o.State.Text+='  |  Update available, see More'}
    $hit=@(OverlayOf $over $car.Spawn)
    if($hit){
        $o.State.Text+="  |  Another mod covers this car: $(OverlayName $hit[0])"
        if($on){$covered+="$($car.Name): $(OverlayName $hit[0])"}
    }
    $o.State.Foreground=Color $(if($hit -and $on){'Warn'}elseif($car.State -eq 'on'){'Good'}elseif($car.State -eq 'off'){'Soft'}else{'Warn'})
    $has=Exists "$here\sound-library\$id\hazey-sound\rpm.txt"
    $active="rep-$id" -in $ids
    $o.Audio.IsChecked=$active
    $reason=if(!$has){'No sound pack included'}elseif(!$script:Mods){'Select a launcher in Settings'}elseif($car.State -ne 'on'){'Enable this replacement first'}else{ViseProblem}
    $o.Audio.Content=if($has -or $active){'Custom sound'}else{'Custom sound (not included)'}
    $o.Audio.IsEnabled=!$busy -and ($active -or !$reason)
    $o.Audio.ToolTip=if($reason){$reason}else{'Use the included sound pack'}
    $o.Audio.Opacity=if($o.Audio.IsEnabled){1.0}else{0.52}
    Fade $o.Photo $(if($on){1}else{0.48}) 120
 }
 Fit
 $uiStatus.Text="$enabled of $($items.Count) replacements on"
 $uiDot.Fill=Color $(if($enabled){'Good'}else{'Soft'})
 $uiAllOff.IsEnabled=!$busy -and !$half
 Show $uiAllOff ($enabled -gt 0)
 $msg=if($busy){'Close the game and launcher to make changes.'}elseif($half){'The last change stopped midway. Restore the backup before continuing.'}elseif(!$game){'Show this app where your game is: click the file levels.rpf, or pick the folder it is in.'}elseif($covered){"Another mod puts its own model over your car. You will see that one, or a mix of both. Remove these files or turn that mod off. In Real Florida Overhaul: untick Car badges.`n$($covered -join "`n")"}elseif($script:Notes -or (Get-ReplacementNotes)){@(@(Get-ReplacementNotes)+@($script:Notes)) -join "`n"}
 Show $uiBanner ([bool]$msg)
 $uiBannerTitle.Text=if($covered -and !$busy -and !$half -and $game){'Another mod is in the way'}elseif(!$busy -and !$half -and $game -and $msg){'A car was skipped'}else{'Replacers'}
 $uiBannerText.Text=$msg
 Show $uiBannerBtn (!$busy -and ($half -or !$game))
 $uiBannerBtn.Content=if($half){'Restore'}else{'Find game'}
 $script:BannerDo=if($half){{Restore-Replacements;Sync-ReplacementSound}}else{{Pick-ReplacementFolder}}
}
function Wire-Stream($o,$c){
 $o.Switch.Add_Click({
    $script:VisePick=$this.Tag
    $script:ViseOn=[bool]$this.IsChecked
    $this.IsChecked=!$script:ViseOn
    if($script:ViseOn){Try-Do {Set-StreamCar $script:VisePick $true}}
    elseif($script:ViseItems[$script:VisePick].AddOn -or $script:ViseItems[$script:VisePick].Package){
        Ask "Turn the $($script:ViseItems[$script:VisePick].Name) off?" 'Do you own this car in the game? Sell it there and save first. A save with a car that is gone can end on a black screen.' 'Turn off' {Set-StreamCar $script:VisePick $false}
    }else{Try-Do {Set-StreamCar $script:VisePick $false}}
 })
 $o.Copy.Add_Click({
    $code="$(@($script:ViseItems[$this.Tag].Cars)[0])"
    try{[Windows.Clipboard]::SetText($code);Toast "Copied $code"}catch{Toast $code}
 })
 $ctx=New-Object Windows.Controls.ContextMenu -Property @{Placement='Bottom';PlacementTarget=$o.Menu}
 foreach($entry in @('Readme and credits',{
    $car=$script:ViseItems[$this.Tag]
    Ask $car.Name $(if($car.Info){[io.file]::ReadAllText($car.Info).Trim()}else{'No readme included.'}) 'Close' $null
 }),@('Programs in this mod',{
    $car=$script:ViseItems[$this.Tag]
    Ask 'Programs in this mod' $(if($car.Programs){"This app only installs car files, never programs or scripts. This mod came with:`n`n$($car.Programs -join "`n")`n`nWithout them a part of the mod may not work, such as lights or sound. Some add-on cars do not spawn without them. Do you trust the maker? Then follow the readme and copy them yourself."}else{'None. This mod only holds car files.'}) 'Close' $null
 }),@('Open folder',{Start-Process explorer.exe ('"'+$script:ViseItems[$this.Tag].Folder+'"')}),@('Remove car...',{
    $script:VisePick=$this.Tag
    Ask "Remove the $($script:ViseItems[$script:VisePick].Name)?" 'The car goes to the recycle bin. Do you own it in the game? Sell it there and save first.' 'Remove car' {Remove-StreamCar $script:VisePick;Toast 'Car removed'} $true
 })){
    $item=New-Object Windows.Controls.MenuItem -Property @{Header=$entry[0];Tag=$c.Id}
    $item.Add_Click($entry[1]);$null=$ctx.Items.Add($item)
 }
 $ctx.Items[3].IsEnabled=!$script:Running
 $o.Menu.ContextMenu=$ctx
 $o.Menu.Add_Click({$this.ContextMenu.IsOpen=$true})
}
function Draw-StreamPage{
 $script:Key='[vise]'
 $script:Cards=@{};$script:ViseItems=@{}
 $uiCars.Children.Clear()
 $items=@(Read-StreamCars|Sort-Object Name)
 $busy=$script:Running
 $issue=if($script:Mods){StreamProblem}else{''}
 $uiFolder.ToolTip='Find your launcher'
 $uiFolderText.Text=if($script:Base){"Launcher: $script:Base"}else{'Find your launcher'}
 $uiFolder.IsEnabled=!$busy
 $uiAdd.IsEnabled=!$busy
 $uiEmptyBtn.IsEnabled=!$busy
 Show $uiEmptyBtn $true
 if($script:Mods){
    $uiEmptyBtn.Content='Add car'
    $uiEmptyTitle.Text='Cars made for VISE'
    $uiEmptyText.Text='Mods with a "mods\stream" folder or a VISE package go here. Drop the zip, .rar, .7z or unpacked folder in this window.'
 }else{
    $uiEmptyBtn.Content='Find launcher'
    $uiEmptyTitle.Text='First, find your launcher'
    $uiEmptyText.Text=if($script:StartNote){$script:StartNote}else{'Cars for VISE go in the launcher folder.'}
 }
 Show $uiAdd ([bool]$items);Show $uiScroll ([bool]$items);Show $uiEmpty (!$items)
 $enabled=0
 foreach($car in $items){
    $script:ViseItems[$car.Id]=$car
    $o=NewCard @{Id=$car.Id;IsStream=$true;Picture=$car.Picture}
    $script:Cards[$car.Id]=$o
    $null=$uiCars.Children.Add($o.Root)
    $o.Name.Text=$car.Name
    $what=if($car.Package){'VISE package'}elseif($car.AddOn){'Add-on car'}else{"Replaces $($car.Cars -join ', ')"}
    $o.Sub.Text="$what$(if($car.Version){"  |  version $($car.Version)"})"
    if($car.On){$enabled++}
    $o.Switch.IsChecked=$car.On
    $o.Switch.IsEnabled=!$busy -and ($car.On -or (!$car.Broken -and !$issue))
    $o.State.Text=if($car.Broken){$car.Broken}elseif($car.On){'On'}else{'Off'}
    if($car.Programs){$o.State.Text+="  |  $(if($car.AddOn){'This car needs programs of its maker to spawn. They are not installed. See More.'}else{'This mod also has programs, which are not installed. See More.'})"}
    $o.State.Foreground=Color $(if($car.Broken){'Bad'}elseif($car.On -and $car.Programs -and $car.AddOn){'Warn'}elseif($car.On){'Good'}else{'Soft'})
    Show $o.Copy ([bool]$car.Cars)
    $o.Copy.Content='Copy spawn name'
    Show $o.Audio $false
    Fade $o.Photo $(if($car.On){1}else{0.48}) 120
 }
 Fit
 $uiStatus.Text="$enabled of $($items.Count) VISE cars on"
 $uiDot.Fill=Color $(if($enabled){'Good'}else{'Soft'})
 Show $uiAllOff ($enabled -gt 0)
 $uiAllOff.IsEnabled=!$busy
 $msg=if($busy){'Close the game and launcher to make changes.'}elseif($issue -and $items){$issue}elseif($script:Notes){$script:Notes -join "`n"}
 Show $uiBanner ([bool]$msg)
 $uiBannerTitle.Text=if($busy){'The game or launcher is open'}elseif($issue){'VISE is needed'}else{'Something was skipped'}
 $uiBannerText.Text=$msg
 $uiBannerBtn.Content='OK'
 Show $uiBannerBtn (!$busy -and !$issue -and [bool]$script:Notes)
 $script:BannerDo={$script:Notes=@()}
}
$uiStandalone.Add_Click({ShowPage 'Standalone';Draw})
$uiReplacers.Add_Click({ShowPage 'Replacer';Draw})
$uiStream.Add_Click({ShowPage 'Stream';Draw})
$configMenu=New-Object Windows.Controls.ContextMenu -Property @{Placement='Bottom';PlacementTarget=$uiSetup}
foreach($entry in @('Find launcher...', {PickLauncher}),@('Find game...', {Pick-ReplacementFolder}),@('Installation status',{
 $msg=@("Launcher: $script:Base","Mods: $script:Mods","Game for replacements: $(Get-ReplacementGame)")
 if($script:Mods){
   $issue=ViseProblem
   $msg+=if($issue){$issue}else{"VISE sound support found in $(Join-Path $script:Base (ViseRoot))"}
   $msg+="Active sound packs: $(@((SoundIndex).ids) -join ', ')"
   $msg+="Other loaders: $(@(OtherLoaders) -join ', ')"
   if(!(LauncherKnown)){$msg+='This app does not know this launcher. Standalone cars only work when it loads the mods folder itself, like LARP and VODKA do. Cars for VISE work in every launcher with VISE.'}
   $issue=StreamProblem
   $msg+=if($issue){$issue}else{"Cars for VISE go in $(ViseDir)\mods\stream"}
   if(NotLoaded){$msg+='The launcher did not load the mods folder last time. VODKA: open the Mods tab and turn Native mods on.'}
 }
 Ask 'Installation status' ($msg -join [Environment]::NewLine) 'Close' $null
}),@('Rescan car zips',{
 Try-Do {if($script:Mods){Start-Up}else{ImportFolder}}
}),@('Uninstall old replacement...',{
 $script:OldPath=PickFolder 'Choose the original mod folder with the backup'
 if($script:OldPath){Ask 'Uninstall old replacement?' 'Restore this vehicle from its original backup?' 'Restore' {Remove-OldReplacement $script:OldPath;Sync-ReplacementSound;Hint}}
})){
 $mi=New-Object Windows.Controls.MenuItem -Property @{Header=$entry[0]}
 $mi.Add_Click($entry[1]);$null=$configMenu.Items.Add($mi)
}
$uiSetup.ContextMenu=$configMenu
$uiSetup.Add_Click({
 foreach($i in 0,1,3,4){$configMenu.Items[$i].IsEnabled=!$script:Running}
 $configMenu.IsOpen=$true
})

