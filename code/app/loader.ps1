# Hazey Car Loader 2.0, made by hazey. This part: standalone cars for your launcher, and everything the other parts share.
# This part never changes the files of the game (replacers.psm1 does that, only for cars that replace one). Car files go into mods. Optional audio goes into the scripts and plugins folders of VISE.
#   mods\<car>\ and mods\<car>.dll        one car (the .dll is only the on/off switch, it does nothing itself)
#   mods\hazeyloader.dll, mods\hazeyloader\   the loader that brings the cars into the game, in memory
# It remembers your launcher folder in settings.txt next to this script. It does not use the internet. (One menu item opens the GitHub page in your browser, only when you click it.)
param([ValidateSet('Window','List','On','Off','Add','Remove','Check','Report','RemoveLoader','OtherOff','SoundOn','SoundOff')][string]$Do='Window',[string]$Launcher='',[string]$Car='',[string]$File='',[string]$Picture='',[string]$Scene='')
$ErrorActionPreference='Stop'
$appVersion='2.1.1'
$here=$PSScriptRoot
$top=Split-Path $here -Parent
$note=Join-Path $here 'settings.txt'
$engine=Join-Path $here 'engine'
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem,Microsoft.VisualBasic
Import-Module (Join-Path $here 'replacers.psm1') -Force -DisableNameChecking
. (Join-Path $here 'sound.ps1')
. (Join-Path $here 'native.ps1')
. (Join-Path $here 'stream.ps1')
. (Join-Path $here 'convert.ps1')
. (Join-Path $here 'garage.ps1')
$engineHash=@{
    'HazeyGear.asi'='4dcda8acb02d8715d6f7cf744b1446576c3bc57bbc7ca522defe05e1328180fc'
    'hazeyloader.dll'='103374d1c380b8a703813a0201bc8d61499447b5343603286248e427a9df0a2d'
    'hazeybuild.exe'='820361152953a9565fb685745d6031807c10d651c3003cd63446b71105382503'
    'car_switch.dll'='0999a1a8bc694acc93c1a418687c539eaaab5e465068911caec60de445a67109'
}

$script:Base=$null
$script:Mods=$null
$script:Cars=@()
$script:Notes=@()

# The fingerprint (SHA-256) of some data, to see if a file is exactly the right one.
function HashBytes([byte[]]$b) {
    $s=[Security.Cryptography.SHA256]::Create()
    try{ [BitConverter]::ToString($s.ComputeHash($b)).Replace('-','').ToLowerInvariant() } finally {
        $s.Dispose()
    }
}

function HashFile($f){ HashBytes ([IO.File]::ReadAllBytes($f)) }

function Exists($p){ Test-Path -LiteralPath $p }

# Is the game or launcher open? Then nothing may be changed.
$script:RunNames=@()
function GameRuns {
    [bool](Get-Process -Name (@('loserways','vodka*','larp*','game_scarlett_master','tequila*','ramzes*','insaneramzes*')+$script:RunNames) -ErrorAction SilentlyContinue)
}

# Every change starts with this check.
function MustBeClosed {
    if(!$script:Mods){ throw 'Pick your launcher folder first.' }
    if(GameRuns){ throw 'Close the game and the launcher first.' }
}

# Turns an error of Windows into text that helps.
function Friendly($e) {
    $x=$e.Exception.GetBaseException()
    if($x -is [UnauthorizedAccessException]) {
        "Windows does not allow changes in this folder. Right-click `"Hazey Car Loader.cmd`" and choose Run as administrator.`n`n$($x.Message)"
    } else{ $x.Message }
}

# ---- launcher folder
# A launcher folder has larp.exe or vodka.exe in it, or was used by this loader before.
function IsLauncher($p) {
    $p -and (Exists $p) -and ((Exists (Join-Path $p 'larp.exe')) -or (Exists (Join-Path $p 'bin-test/larp.exe')) -or (Exists (Join-Path $p 'vodka.exe')) -or (Exists (Join-Path $p 'vodka-continued.exe')) -or (Exists (Join-Path $p 'vodka_continued.exe')) -or (Exists (Join-Path $p 'vise_core.dll')) -or (Exists (Join-Path $p 'bin-test\vise_core.dll')) -or (Exists (Join-Path $p 'mods\hazeyloader')))
}

function FindLauncher($p) {
    # the folder itself, its "mods" folder, or one folder deeper
    if(!$p -or !(Exists $p)){ return $null }
    $p=[IO.Path]::GetFullPath($p).TrimEnd('\')
    if((Split-Path $p -Leaf) -eq 'bin-test' -and (Exists (Join-Path $p 'larp.exe'))){$p=Split-Path $p -Parent}
    $l=@($p)
    if((Split-Path $p -Leaf) -eq 'mods'){ $l+=Split-Path $p -Parent }
    foreach($n in 'bin','launcher','LARP','VODKA','VODKA-Continued','InsaneRamZes','RAMZES'){ $l+=Join-Path $p $n }
    if(IsLauncher $p){return $p}
    foreach($bundle in 'RAMZES','InsaneRamZes'){
        $parent=Join-Path $p $bundle
        if(Exists $parent){foreach($child in 'LARP','VODKA','VODKA-Continued','launcher','bin'){$l+=Join-Path $parent $child}}
    }
    $roots=@($l | Where-Object { IsLauncher $_ } | Select-Object -Unique)
    if($roots.Count -gt 1){throw 'Several launchers found. Select the one you actually use.'}
    $roots|Select-Object -First 1
}

# LARP and VODKA load the mods folder themselves. Of other launchers that is not known.
function LauncherKnown {
    foreach($n in 'larp.exe','bin-test\larp.exe','bin\larp.exe','vodka.exe','vodka-continued.exe','vodka_continued.exe'){ if(Exists (Join-Path $script:Base $n)){ return $true } }
    $false
}

# Uses this launcher folder and remembers it.
function SetLauncher($p,[bool]$save=$true) {
    $f=FindLauncher $p
    # another launcher that you picked yourself: it must have a program and a mods folder
    if(!$f -and $save -and (Exists (Join-Path $p 'mods')) -and @(Get-ChildItem -LiteralPath $p -Filter *.exe -File)){ $f=[IO.Path]::GetFullPath($p).TrimEnd('\') }
    if(!$f) {
        throw 'No launcher found in this folder. Pick the folder with larp.exe or vodka.exe in it. Another launcher: pick the folder with its program and its mods folder.'
    }
    $script:Base=$f
    # the programs in the launcher folder also count as "the launcher is open", whatever their name is
    $script:RunNames=@(foreach($d in $f,"$f\bin-test","$f\bin"){ if(Exists $d){ Get-ChildItem -LiteralPath $d -Filter *.exe -File -ErrorAction SilentlyContinue | ForEach-Object BaseName | Where-Object { $_ -notmatch '^(unins|setup|install|7z|powershell|pwsh|python|node|ffmpeg)' -and $_ -notmatch '[\[\]*?]' } } }) | Select-Object -Unique -First 40
    Set-RunNames $script:RunNames
    $script:Mods=Join-Path $f 'mods'
    if((Exists "$f\bin-test\mods\hazeyloader.dll") -and !(Exists "$f\mods\hazeyloader.dll")){$script:Mods=Join-Path $f 'bin-test\mods'}
    if($save){ [IO.File]::WriteAllText($note,$f) }
}

function StartFolder {
    # the remembered folder, or the launcher this app was put in
    $script:StartNote=''
    $l=@()
    if(Exists $note){ $l+=[IO.File]::ReadAllText($note).Trim() }
    $l+=$top
    $l+=Split-Path $top -Parent
    foreach($p in $l) {
        # more than one launcher next to the app is no reason to stop: you choose one in the window
        try{ if($p -and (FindLauncher $p)){ SetLauncher $p $false; return } } catch{ $script:StartNote=$_.Exception.Message }
    }
}

# ---- reading cars
# Reads the description of a car. A strange name is refused, because the name is also used as folder name.
function ReadJson([string]$t) {
    try{ $j=$t | ConvertFrom-Json } catch {
        throw 'The car description is damaged. Download the car again.'
    }
    if($j.name -isnot [string] -or $j.name -notmatch '^[A-Za-z0-9_]{1,40}$' -or $j.name -in 'hazeyloader','stream','textures','s21carloader','LNcarLoader') {
        throw 'This car has a name that is not allowed.'
    }
    $j
}

# All files a car says it needs.
function Needed($j) {
    @(@($j.grafts)+@($j.parts) | Where-Object { $_ } | ForEach-Object { $_.path })+@($j.patches)+@($j.register)+@($j.native_sound.path) | Where-Object {
        $_
    } | Select-Object -Unique
}

# Photo and credits this app already has for some cars.
function KnownFile($id,$f) {
    $p=Join-Path $here "known\$id\$f"
    if(Exists $p){ $p }
}

# Everything the window shows about one car.
function ReadCar($dir) {
    $id=Split-Path $dir -Leaf
    $c=[pscustomobject]@{
        Id=$id
        Name=$id
        Sub=''
        Version=''
        Donor=''
        Model=''
        Dir=$dir
        On=$false
        Broken=''
        Picture=$null
        Info=$null
        HasAudio=$false
        AudioOn=$false
        AudioWanted=$false
        AudioNote='This mod does not include custom sound.'
        Native=$false
        NativeOn=$false
        Volume=100
    }
    try {
        $j=ReadJson ([IO.File]::ReadAllText((Join-Path $dir 's21car.json')))
        $c.Id=$j.name
        if($j.title){ $c.Name=$j.title -replace '\s*\(hazey\)\s*$','' }
        if($j.model -match '^[0-9a-fA-F]{16}$'){ $c.Model='0x'+$j.model.ToUpperInvariant() }
        if($j.sound){ $c.Donor=(Get-Culture).TextInfo.ToTitleCase($j.sound) }
        $k=@((Join-Path $dir 'car.json'),(KnownFile $c.Id 'car.json')) | Where-Object {
            $_ -and (Exists $_)
        } | Select-Object -First 1
        if($k) {
            $x=[IO.File]::ReadAllText($k) | ConvertFrom-Json
            if($x.name){ $c.Name=$x.name }
            $c.Sub="$($x.sub)"
            $c.Donor=if($x.donor){"$($x.donor)"} else{$c.Donor}
        }
        $v=Join-Path $dir 'version.txt'
        $c.Version=if(Exists $v){ [IO.File]::ReadAllText($v).Trim() } elseif($k -and $x.version) {
            "$($x.version)"
        } else{''}
        foreach($f in Needed $j) {
            if($f -match '[\\/:]' -or $f -match '\.\.') {
                $c.Broken='This car wants to use files outside its own folder.'
                break
            }
            if(!(Exists (Join-Path $dir $f))) {
                $c.Broken='A file of this car is missing. Add its zip again.'
                break
            }
        }
    } catch{ $c.Broken=$_.Exception.Message }
    try{
        $c.AudioOn=$c.Id -in (SoundIndex).ids
        if(Exists (Join-Path $dir 'hazey-sound/rpm.txt')){
            $c.HasAudio=[bool](PackInfo $c)
            $c.AudioWanted=$c.HasAudio -and !(Exists (Join-Path $dir 'hazey-sound/off'))
            $c.AudioNote=ViseProblem
            if(!$c.AudioNote){$c.AudioNote='Use the included RPM sounds. Uncheck to use the original engine.'}
        }
    }catch{$c.AudioNote=$_.Exception.Message}
    ReadNative $c $j
    $c.On=Exists (Join-Path $script:Mods "$($c.Id).dll")
    $c.Picture=@((Join-Path $dir 'preview.jpg'),(KnownFile $c.Id 'preview.jpg')) | Where-Object {
        $_ -and (Exists $_)
    } | Select-Object -First 1
    $c.Info=@((Join-Path $dir 'info.txt'),(KnownFile $c.Id 'info.txt'),(Join-Path $dir 'README.txt')) | Where-Object {
        $_ -and (Exists $_)
    } | Select-Object -First 1
    $c
}

# Looks in the mods folder again: which cars are there, and which are on.
function Refresh {
    $script:Cars=@()
    if($script:Mods -and (Exists $script:Mods)) {
        $script:Cars=@(Get-ChildItem -LiteralPath $script:Mods -Directory | Where-Object {
            Exists (Join-Path $_.FullName 's21car.json')
        } | ForEach-Object { ReadCar $_.FullName } | Sort-Object Name)
    }
}

# One car by its short name.
function GetCar($id) {
    $c=$script:Cars | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    if(!$c){ throw "This car is not here: $id" }
    $c
}

# Other loaders that cannot run together with this one.
function OtherLoaders {
    if($script:Mods) {
        foreach($n in 's21carloader.dll','LNcarLoader.dll') {
            if(Exists (Join-Path $script:Mods $n)){ $n }
        }
    }
}

# Turns the other loader off by renaming it. Nothing is deleted.
function OtherOff {
    MustBeClosed
    foreach($n in OtherLoaders) {
        $f=Join-Path $script:Mods $n
        if(Exists "$f.disabled"){ [IO.File]::Delete("$f.disabled") }
        [IO.File]::Move($f,"$f.disabled")
    }
}

# ---- the loader itself
function BuiltAt([byte[]]$b){ [BitConverter]::ToUInt32($b,[BitConverter]::ToInt32($b,60)+8) }  # when a .dll or .exe was made

# Reads a file from files\engine and checks that it is exactly the one made by hazey.
function OwnFile($n) {
    $f=Join-Path $engine $n
    if(!(Exists $f)) {
        throw "$n is missing from this app. A virus scanner may have removed it: check its quarantine, or unzip the app again."
    }
    $b=[IO.File]::ReadAllBytes($f)
    if((HashBytes $b) -ne $engineHash[$n]) {
        throw "$n of this app is damaged. Unzip the app again."
    }
    ,$b
}

# Puts the loader in the mods folder. A newer one that is already there stays.
function PutLoader {
    $dir=Join-Path $script:Mods 'hazeyloader'
    $null=[IO.Directory]::CreateDirectory($dir)
    foreach($p in @('hazeybuild.exe',$dir),@('hazeyloader.dll',$script:Mods)) {
        $new=OwnFile $p[0]
        $to=Join-Path $p[1] $p[0]
        if(Exists $to) {
            $old=[IO.File]::ReadAllBytes($to)
            if((HashBytes $old) -eq (HashBytes $new)){ continue }
            try {
                if((BuiltAt $old) -gt (BuiltAt $new)){ continue }
            } catch{}
        }  # a newer loader stays
        [IO.File]::WriteAllBytes("$to.new",$new)
        if(Exists $to){ [IO.File]::Delete($to) }
        [IO.File]::Move("$to.new",$to)
    }
    $d=Join-Path $script:Mods 'hazeyloader.dll.disabled'
    if(Exists $d){ [IO.File]::Delete($d) }
}

# When a car is on, the newest loader of this app is put in the mods folder. A newer one that is already there stays.
function UpdateLoader {
    if(!$script:Mods -or (GameRuns) -or (OtherLoaders) -or !@($script:Cars | Where-Object On)) {
        return
    }
    PutLoader
}

# VISE wrote its log after the loader was put there, but the loader never wrote anything: the launcher skipped the mods folder.
function NotLoaded {
    $v=ViseDir
    $d=Join-Path $script:Mods 'hazeyloader.dll'
    if(!$v -or !(Exists $d) -or !(Exists "$v\vise.log") -or (Exists (Join-Path $script:Mods 'hazeyloader\hazeyloader.log'))){ return $false }
    $put=(Get-Item -LiteralPath $d).LastWriteTimeUtc
    foreach($c in $script:Cars | Where-Object On){ $t=(Get-Item -LiteralPath (Join-Path $script:Mods "$($c.Id).dll")).CreationTimeUtc; if($t -gt $put){ $put=$t } }
    (Get-Item -LiteralPath "$v\vise.log").LastWriteTimeUtc -gt $put.AddMinutes(1)
}

# Reads in the log of the loader why the cars were not in the game the last time.
function LastProblem {
    # what the loader wrote down when the cars did not get into the game the last time
    if(!$script:Mods -or !@($script:Cars | Where-Object On)){ return }
    if(NotLoaded){ return 'Your launcher did not load the mods folder. In VODKA: open the Mods tab and turn Native mods on. Then start the game from this same launcher folder.' }
    $l=Join-Path $script:Mods 'hazeyloader\hazeyloader.log'
    $d=Join-Path $script:Mods 'hazeyloader.dll'
    if(!(Exists $l) -or !(Exists $d)){ return }
    if((Get-Item -LiteralPath $d).LastWriteTimeUtc -gt (Get-Item -LiteralPath $l).LastWriteTimeUtc) {
        return
    }  # the loader was replaced since
    try {
        $f=[IO.File]::Open($l,'Open','Read','ReadWrite')
        try{ $t=(New-Object IO.StreamReader $f).ReadToEnd() } finally{ $f.Dispose() }
    } catch{ return }
    if($t -match 'PROBLEM: ([^\r\n]+)'){ $matches[1] }
}

# ---- Menyoo: a small script per car, only when Menyoo is there
# Where the Menyoo script of a car goes. Nothing when Menyoo is not in this launcher.
function MenyooFile($c) {
    if($c.Model -and $c.Id) {
        foreach($p in $script:Base,$script:Mods) {
            $d=Join-Path $p 'menyooStuff'
            if(Exists $d){ return (Join-Path $d "scripts\hazey_$($c.Id).ms") }
        }
    }
}

# Writes or removes that script. It only spawns the car.
function MenyooScript($id,[bool]$on) {
    $c=GetCar $id
    $f=MenyooFile $c
    if(!$f){ return }
    if($on) {
        $n=$c.Name -replace '[^\w \-().]',''
        $null=[IO.Directory]::CreateDirectory((Split-Path $f -Parent))
        [IO.File]::WriteAllText($f,"# $n (add-on): spawns the car and puts the player in it`r`nnotify $n | Spawning the car`r`nspawn_vehicle $($c.Model) on`r`n",(New-Object Text.UTF8Encoding($false)))
    }
    elseif(Exists $f){ [IO.File]::Delete($f) }
}

# ---- on, off, remove
# On = the small .dll with the name of the car is there. The launcher and the loader look at that.
function TurnOn($id) {
    MustBeClosed
    $c=GetCar $id
    if($c.Broken){ throw $c.Broken }
    if(OtherLoaders) {
        throw "Another car loader is on: $(@(OtherLoaders) -join ', '). Two loaders do not work together, turn that one off first."
    }
    if($c.Model) {
        $o=$script:Cars | Where-Object { $_.On -and $_.Id -ne $c.Id -and $_.Model -eq $c.Model } | Select-Object -First 1
        if($o) {
            throw "$($c.Name) and $($o.Name) use the same spot in the game. Turn $($o.Name) off first."
        }
    }
    PutLoader
    $f=Join-Path $script:Mods "$($c.Id).dll"
    # a .dll that is there already stays: a maker's own one can do more than switch the car on
    if(!(Exists $f)) {
        if(Exists "$f.disabled"){ [IO.File]::Move("$f.disabled",$f) }
        else{ [IO.File]::WriteAllBytes($f,(OwnFile 'car_switch.dll')) }
    }
    try{ MenyooScript $c.Id $true } catch{}
    Refresh
    EnablePack $c.Id
    Refresh
}

# Off = that .dll gets .disabled behind its name. The car itself stays.
function TurnOff($id) {
    MustBeClosed
    $c=GetCar $id
    SetAudio $c.Id $false
    try{ MenyooScript $c.Id $false } catch{}
    $f=Join-Path $script:Mods "$($c.Id).dll"
    if(Exists $f) {
        if(Exists "$f.disabled"){ [IO.File]::Delete("$f.disabled") }
        [IO.File]::Move($f,"$f.disabled")
    }
    Refresh
}

# To the recycle bin, so you can get it back.
function Bin($p) {
    if(!(Exists $p)){ return }
    if((Get-Item -LiteralPath $p -Force).PSIsContainer) {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($p,'OnlyErrorDialogs','SendToRecycleBin')
    } else {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p,'OnlyErrorDialogs','SendToRecycleBin')
    }
}

# Takes a car out of the mods folder, to the recycle bin.
function RemoveCar($id) {
    $c=GetCar $id
    TurnOff $id
    Bin $c.Dir
    Bin (Join-Path $script:Mods "$($c.Id).dll.disabled")
    Refresh
}

# Takes the loader out, only when all cars are off.
function RemoveLoader {
    MustBeClosed
    Refresh
    if(@($script:Cars | Where-Object On)){ throw 'Turn all cars off first.' }
    if(@((SoundIndex).ids|Where-Object {$_}).Count){throw 'Turn off custom sound before removing the loader.'}
    Bin (Join-Path $script:Mods 'hazeyloader.dll')
    Bin (Join-Path $script:Mods 'hazeyloader')
}

# ---- adding a car: a zip, or a folder with an unzipped car. Only car data is taken over, never a program from the zip.
# First everything is checked and unpacked next to the old version. Only when that worked, the two are swapped.
function AddCar($src) {
    MustBeClosed
    $zip=$null
    if((Get-Item -LiteralPath $src).PSIsContainer) {
        $l=@(Get-ChildItem -LiteralPath $src -Recurse -File -Depth 3 | ForEach-Object {
            [pscustomobject]@{
                Path=$_.FullName.Substring($src.TrimEnd('\').Length+1).Replace('\','/')
                Size=$_.Length
                From=$_.FullName
            }
        })
    } else {
        try{ $zip=[IO.Compression.ZipFile]::OpenRead($src) } catch {
            throw 'This is not a zip file, or it is damaged. Download it again.'
        }
        $l=@($zip.Entries | Where-Object { $_.Name } | ForEach-Object {
            [pscustomobject]@{
                Path=$_.FullName.Replace('\','/')
                Size=$_.Length
                From=$_
            }
        })
    }
    $read={
        param($e)
        if($e.Size -gt 200MB){ throw 'A file in this car is too big.' }
        if($e.From -is [string]){ $b=[IO.File]::ReadAllBytes($e.From) } else {
            $s=$e.From.Open()
            $m=New-Object IO.MemoryStream
            try{ $s.CopyTo($m); $b=$m.ToArray() } finally{ $s.Dispose() }
        }
        ,$b
    }
    try {
        $found=@($l | Where-Object { $_.Path -match '(^|/)s21car\.json$' })
        if(!$found) {
            if($l | Where-Object { $_.Path -match '(^|/)car\.dat$' }) {
                throw 'This car replaces a car of the game. Add its zip again.'
            }
            if($l | Where-Object { $_.Path -match 'lncar\.json$' }) {
                throw 'This car is made for LNcarLoader only and does not work here.'
            }
            throw 'There is no standalone car in this file.'
        }
        $done=@()
        foreach($f in $found) {
            $base=$f.Path.Substring(0,$f.Path.Length-'s21car.json'.Length)
            $j=ReadJson ([Text.Encoding]::UTF8.GetString((& $read $f)).TrimStart([char]0xFEFF))
            $id=$j.name
            # what the car itself asks for comes along too, whatever kind of file it is, but never a program
            $asked=@(Needed $j | Where-Object { $_ -notmatch '\.(exe|dll|asi|com|scr|msi|cmd|bat|ps1|vbs|js|lua|luau|lnk)$' })
            $own=@($l | Where-Object {
                $_.Path.StartsWith($base) -and $_.Path.Substring($base.Length) -notmatch '/' -and ($_.Path -match '\.(json|zft|zdr|s21\w+|txt|jpg)$' -or $_.Path.Substring($base.Length) -in $asked)
            })
            $names=@($own | ForEach-Object { $_.Path.Substring($base.Length) })
            foreach($n in $names) {
                if($n -notmatch '^[\w. \-()]+$' -or $n -match '\.\.') {
                    throw "This car has a file name that is not allowed: $n"
                }
            }
            foreach($n in Needed $j) {
                if($n -notin $names) {
                    throw "This car is not complete ($n is missing). Download it again."
                }
            }
            $null=[IO.Directory]::CreateDirectory((Join-Path $script:Mods 'hazeyloader'))
            $new=Join-Path $script:Mods "hazeyloader\new-$id"
            if(Exists $new){ [IO.Directory]::Delete($new,$true) }
            $null=[IO.Directory]::CreateDirectory($new)
            foreach($e in $own) {
                [IO.File]::WriteAllBytes((Join-Path $new $e.Path.Substring($base.Length)),(& $read $e))
            }
            $root=if($base -match '^(.*?)mods/[^/]+/$'){ $matches[1] } else{ $base }
            foreach($n in 'README.txt','preview.jpg','info.txt') {
                $e=$l | Where-Object { $_.Path -eq "$root$n" } | Select-Object -First 1
                if($e -and !(Exists (Join-Path $new $n)) -and $found.Count -eq 1) {
                    [IO.File]::WriteAllBytes((Join-Path $new $n),(& $read $e))
                }
            }
            $r=Join-Path $new 'README.txt'
            if(!(Exists (Join-Path $new 'version.txt')) -and (Exists $r)) {
                $one=[IO.File]::ReadAllLines($r) | Select-Object -First 1
                if($one -match '(\d+\.\d+(\.\d+)?)') {
                    [IO.File]::WriteAllText((Join-Path $new 'version.txt'),$matches[1])
                }
            }
            $hasSound=$false
            if($found.Count -eq 1){
                SavePack $l ($root+'SOUND/') $new $read $j.model
            }
            # some makers keep the sound inside the folder of the car
            if(!(Exists (Join-Path $new 'hazey-sound/rpm.txt'))){ SavePack $l ($base+'hazey-sound/') $new $read $j.model }
            $hasSound=Exists (Join-Path $new 'hazey-sound/rpm.txt')
            $dir=Join-Path $script:Mods $id
            $was=Exists $dir
            $before=''
            if($was){ $before=(ReadCar $dir).Version }
            $old=Join-Path $script:Mods "hazeyloader\old-$id"
            if($was -and (Exists "$dir\hazey-sound\rpm.txt") -and !(SameSound "$dir\hazey-sound" "$new\hazey-sound")){
                $copy=Join-Path $script:Mods ("hazeyloader\sound-backups\"+$id+"-"+(Get-Date -Format 'yyyyMMdd-HHmmss'))
                if(Exists $copy){ $copy+='-'+[guid]::NewGuid().ToString('N').Substring(0,6) }
                $null=[io.directory]::CreateDirectory($copy)
                foreach($part in 'idle','low','mid','high','dsg1','dsg2','down1','down2','pop1','pop2','pop3','turbo','start','rpm','sound','off'){
                    $file=switch($part){'rpm'{'rpm.txt'} 'sound'{'sound.json'} 'off'{'off'} default{"$part.wav"}}
                    if(Exists "$dir\hazey-sound\$file"){[io.file]::Copy("$dir\hazey-sound\$file","$copy\$file")}
                }
            }
            if(Exists $old){ [IO.Directory]::Delete($old,$true) }
            $active=$id -in (SoundIndex).ids
            if($was -and $hasSound -and (Exists (Join-Path $dir 'hazey-sound/off'))){
                [IO.File]::WriteAllText((Join-Path $new 'hazey-sound/off'),'off')
            }
            if($was){ KeepNative $dir $new }
            if($active){SetAudio $id $false}
            if($was){ [IO.Directory]::Move($dir,$old) }
            try{ [IO.Directory]::Move($new,$dir) } catch {
                if($was){ [IO.Directory]::Move($old,$dir) }
                if($active){SetAudio $id $true}
                throw
            }
            if(Exists $old){ [IO.Directory]::Delete($old,$true) }
            Refresh
            $now=ReadCar $dir
            if($now.On -and $hasSound){EnablePack $id}
            $done+=[pscustomobject]@{
                Id=$id
                Name=$now.Name
                Updated=$was
                Before=$before
                Version=$now.Version
            }
        }
        Refresh
        $done
    } finally {
        if($zip){ $zip.Dispose() }
    }
}

# Is this the same sound pack? Then no copy of the old one is needed.
function SameSound($a,$b) {
    $x=@(Get-ChildItem -LiteralPath $a -File | Where-Object Name -ne 'off')
    if(!(Exists $b) -or @(Get-ChildItem -LiteralPath $b -File | Where-Object Name -ne 'off').Count -ne $x.Count){ return $false }
    foreach($f in $x){ $g=Join-Path $b $f.Name; if(!(Exists $g) -or (HashFile $f.FullName) -ne (HashFile $g)){ return $false } }
    $true
}

# "0.2" as a number that can be compared.
function VersionOf($v) {
    $x=New-Object Version
    if([Version]::TryParse($v,[ref]$x)){ $x } else{ $null }
}

# ---- check: the loader prepares the cars for the game now, so the first start is quick and a problem shows up here
# Starts hazeybuild.exe. It reads the game files and writes the result in mods\hazeyloader\cache.
function StartCheck {
    $x=Join-Path $script:Mods 'hazeyloader\hazeybuild.exe'
    if(!(Exists $x)){ return $null }
    $i=New-Object Diagnostics.ProcessStartInfo -Property @{
        FileName=$x
        Arguments="`"$($script:Mods)`""
        UseShellExecute=$false
        CreateNoWindow=$true
        RedirectStandardOutput=$true
        RedirectStandardError=$true
        StandardOutputEncoding=[Text.Encoding]::UTF8
        StandardErrorEncoding=[Text.Encoding]::UTF8
    }
    $p=[Diagnostics.Process]::Start($i)
    [pscustomobject]@{
        Process=$p
        Out=$p.StandardOutput.ReadToEndAsync()
        Err=$p.StandardError.ReadToEndAsync()
    }
}

# What did hazeybuild.exe say, and about which car?
function EndCheck($k) {
    # result per car
    $k.Process.WaitForExit()
    $t="$($k.Out.Result)$($k.Err.Result)"
    $r=[pscustomobject]@{
        Ok=$k.Process.ExitCode -eq 0
        NoGame=$false
        Text=''
        Cars=@{}
        Left=@()
    }
    [IO.File]::WriteAllText((Join-Path $script:Mods 'hazeyloader\check.txt'),$t)
    if($r.Ok) {
        $l=Join-Path $script:Mods 'hazeyloader\cache\s21build.log'
        if(Exists $l) {
            # a car with a fault is left out, the others still work
            foreach($m in [regex]::Matches([IO.File]::ReadAllText($l),'(?m)^car (\w+): not loaded: (.*)$')) {
                $r.Cars[$m.Groups[1].Value]="Left out: $($m.Groups[2].Value.Trim())"
                $r.Left+=$m.Groups[1].Value
            }
            foreach($m in [regex]::Matches([IO.File]::ReadAllText($l),'(?m)^car (\w+): own sound left out: (.*)$')) {
                $r.Cars[$m.Groups[1].Value]="Works, but with the sound of its donor: $($m.Groups[2].Value.Trim())"
            }
            foreach($m in [regex]::Matches([IO.File]::ReadAllText($l),'(?m)^car (\w+): (already in the game.*|(?!own sound).* left out: .*)$')) {
                $r.Cars[$m.Groups[1].Value]=if($m.Groups[2].Value -like 'already*') {
                    'Already in the game in another way, so not added twice'
                } else{'Works, but a badge or texture was skipped because of another mod'}
            }
        }
    }
    elseif($t -like "*game's folder is not found*") {
        $r.NoGame=$true
        $r.Text='The game itself was not found. Show me where it is.'
    }
    else {
        # the reason is on the line that starts with s21build; the lines before it only say what was done
        $r.Text=if($t -match '(?m)^s21build: (.+)$'){ $matches[1].Trim() } else{ ($t -split "`n")[0].Trim() }
        if(!$r.Text){ $r.Text='The loader stopped without a message.' }
        if($t -match 'car (\w+):'){ $r.Cars[$matches[1]]=$r.Text }
    }
    $r
}

# Writes down where the game is, for when the loader cannot find it by itself.
# The path may be a file of the game, its folder, or a folder around it.
function SetGame($p) {
    $d=if([IO.File]::Exists($p)){ Split-Path $p -Parent } else{ $p }
    $g=@($d,(Join-Path $d 'game')) | Where-Object { Exists (Join-Path $_ 'game_scarlett_master.exe') } | Select-Object -First 1
    if(!$g) {
        $g=Find-Game $p
        if(!(Exists (Join-Path $g 'game_scarlett_master.exe'))) {
            throw "levels.rpf is in this folder, but game_scarlett_master.exe is not. Standalone cars need that file of the game.`n`nFolder: $g"
        }
    }
    $null=[IO.Directory]::CreateDirectory((Join-Path $script:Mods 'hazeyloader'))
    [IO.File]::WriteAllText((Join-Path $script:Mods 'hazeyloader\hazeyloader.ini'),"game=$([IO.Path]::GetFullPath($g))`r`n",(New-Object Text.UTF8Encoding($false)))
}

# You pick the game once, for both kinds of cars. $main is the page you picked it on: only a problem there is shown.
function UseGame($p,$main) {
    if($main -eq 'Replacer') {
        Select-ReplacementGame $p
        Sync-ReplacementSound
        if($script:Mods){ try{ SetGame $p } catch{} }
    } else {
        SetGame $p
        if(!(Get-ReplacementGame)){ try{ Select-ReplacementGame $p } catch{} }
    }
}

# The game for replacement cars is not known yet: looks where the loader for standalone cars or the launcher wrote it down.
function GuessGame {
    if(!$script:Mods -or (Get-ReplacementGame)){ return }
    $l=@()
    $f=Join-Path $script:Mods 'hazeyloader\hazeyloader.ini'
    if((Exists $f) -and [IO.File]::ReadAllText($f) -match '(?m)^\s*game\s*=\s*"?([^"\r\n]+)'){ $l+=$matches[1].Trim() }
    $f=Join-Path $script:Base 'game-dir.txt'
    if(Exists $f){ $l+=[IO.File]::ReadAllText($f).Trim().Trim('"') }
    $up=Split-Path $script:Base -Parent
    if($up){ $l+=(Join-Path $up 'game') }
    foreach($p in $l){ try{ if($p -and (Test-Path -LiteralPath (Join-Path $p 'levels.rpf'))){ Select-ReplacementGame $p; return } } catch{} }
}

function Report {
    # text to send along with a question; the name of the Windows user is taken out
    $o=New-Object Text.StringBuilder
    $null=$o.AppendLine("Hazey Car Loader $appVersion").AppendLine("Windows $([Environment]::OSVersion.Version)").AppendLine("Launcher: $($script:Base)")
    if(Get-LastFileProblem){ $null=$o.AppendLine("File access: $(Get-LastFileProblem)") }
    foreach($c in $script:Cars) {
        $null=$o.AppendLine("Car: $($c.Id) | $($c.Name) | $($c.Version) | $(if($c.On){'on'}else{'off'}) $($c.Broken)")
    }
    foreach($n in OtherLoaders){ $null=$o.AppendLine("Other loader: $n") }
    if($script:Base) {
        $null=$o.AppendLine("Known launcher: $(LauncherKnown) | VISE: $(if($null -ne (ViseRoot)){"yes, $(ViseDir)"}else{'not found'})")
        $null=$o.AppendLine("Sound: $(ViseProblem) | on: $(@((SoundIndex).ids) -join ', ')")
        $null=$o.AppendLine("Cars for VISE: $(StreamProblem)")
        foreach($c in Read-StreamCars){ $null=$o.AppendLine("VISE car: $($c.Id) | $($c.Name) | $($c.Version) | $(if($c.On){'on'}else{'off'}) | programs in zip: $($c.Programs.Count) $($c.Broken)") }
    }
    $null=$o.AppendLine("Game for replacers: $(Get-ReplacementGame)")
    try {
        $over=Get-Overlays
        foreach($c in Read-Replacements) {
            $null=$o.AppendLine("Replacer: $($c.Spawn) | $($c.Name) | $($c.Id) | $($c.State)$(if($c.Newer){' | newer version here'})")
            foreach($f in OverlayOf $over $c.Spawn){ $null=$o.AppendLine("  covered by: $(OverlayName $f)") }
        }
        foreach($n in Get-ReplacementNotes){ $null=$o.AppendLine("Skipped: $n") }
        if(Test-Recovery){ $null=$o.AppendLine('The last change of a replacer stopped midway.') }
    } catch{ $null=$o.AppendLine("Replacers: $($_.Exception.Message)") }
    if($script:Mods) {
        $null=$o.AppendLine("In mods: $((Get-ChildItem -LiteralPath $script:Mods -Filter *.dll* -File -ErrorAction SilentlyContinue | ForEach-Object Name) -join ', ')")
        foreach($f in 'check.txt','build.txt','cache\s21build.log','hazeyloader.log') {
            $p=Join-Path $script:Mods "hazeyloader\$f"
            if(Exists $p) {
                $null=$o.AppendLine("--- $f").AppendLine((@(Get-Content -LiteralPath $p -TotalCount 80) -join "`r`n"))
            }
        }
    }
    $t=$o.ToString()
    if($env:USERNAME) {
        $t=$t -ireplace ('(?<=\\)'+[regex]::Escape($env:USERNAME)+'(?=\\|\s|$)'),'user'
    }
    $t
}

if($Do -eq 'Window'){ . (Join-Path $here 'window.ps1'); return }
# ---- without the window, for tests
try {
    SetLauncher $Launcher $false
    Refresh
    switch($Do) {
        'SoundOn'{ChooseAudio $Car $true}
        'SoundOff'{ChooseAudio $Car $false}
        'On'{TurnOn $Car}
        'Off'{TurnOff $Car}
        'Add' {
            AddCar $File | ForEach-Object { "$($_.Id)|$($_.Updated)|$($_.Before)|$($_.Version)" }
        }
        'Remove'{RemoveCar $Car}
        'RemoveLoader'{RemoveLoader}
        'OtherOff'{OtherOff}
        'Report'{Report}
        'Check' {
            $k=StartCheck
            if(!$k){ throw 'no loader' }
            $r=EndCheck $k
            "check ok=$($r.Ok) nogame=$($r.NoGame) $($r.Text)"
            $r.Cars.GetEnumerator() | ForEach-Object { "$($_.Key): $($_.Value)" }
        }
    }
    foreach($c in $script:Cars) {
        "car $($c.Id)|$($c.Name)|$($c.Version)|$($c.Donor)|$($c.Model)|on=$($c.On)|$($c.Broken)"
    }
} catch{ "ERROR $(Friendly $_)"; exit 1 }
