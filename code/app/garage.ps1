# Shared pack support. Only data is read from downloaded archives.
# What is in this zip: Standalone, Replacer and/or Stream (a car for VISE). Nothing known: the reason, in words that help.
function PackKinds($path){
 try{$zip=[IO.Compression.ZipFile]::OpenRead($path)}catch{throw 'This is not a zip file, or it is damaged. Download it again.'}
 try{
  $all=@($zip.Entries|Where-Object Name)
  $kinds=@()
  if($all|Where-Object Name -eq 's21car.json'){$kinds+='Standalone'}
  if($all|Where-Object Name -eq 'car.dat'){$kinds+='Replacer'}
  if(!$kinds -and ($all|Where-Object Name -eq 'lncar.json')){throw 'This car is made for LNcarLoader only. Ask the maker for a version with s21car.json.'}
  if(!$kinds -and @(StreamRows $all)){$kinds+='Stream'}
  if(!$kinds -and (ForeignReplacer $all)){return 'Foreign'}
  if($kinds){return $kinds}
  if($all|Where-Object Name -match '\.(zip|7z|rar)$'){return 'Nested'}
  $has={param($x) [bool]($all|Where-Object Name -match "\.($x)$")}
  # forms that only work with the tool they were made for
  foreach($t in @('^patches\.txt$|^recipe\.bin$','a loader with a "cars" folder, such as Autoport'),@('^opensix-lite\.txt$|\.(o6mod|o6veh)$','OpenSix'),@('^vicemod\.json$','ViceHook'),@('^vicerpf-mod\.json$|^liste\.txt$','vicerpf'),@('\.(vicar|oasis)$','OASIS'),@('^(rvr-package\.ini|.*\.vehicle)$','Vehicle Forge'),@('\.bikepack$','Bikepack')){
   if($all|Where-Object Name -match $t[0]){throw "This mod is made for $($t[1]) only. Follow the instructions of its maker, or ask for a version with s21car.json."}
  }
  if(&$has 'yft|ytd'){throw 'This is a car for GTA V (.yft). It must be converted for GTA VI first.'}
  if(&$has 'glb|gltf|fbx|obj|blend'){throw 'This is a 3D model, not a car for the game yet.'}
  if(&$has 'rpf'){throw 'This mod comes with a whole game archive (.rpf). This app does not replace whole archives.'}
  if(&$has 'asi|luau|lua|dll|exe'){throw 'This zip holds a program or script, not a car. Follow the instructions of its maker.'}
  throw 'There is no car in this file.'
 }finally{$zip.Dispose()}
}
# Makes a zip of a folder, a .rar or a .7z, so everything goes the same way after that. Programs are left out.
function PackFolder($dir,$to){
 $dir=[IO.Path]::GetFullPath($dir).TrimEnd('\')
 if($script:Base -and $script:Base.StartsWith($dir,[StringComparison]::OrdinalIgnoreCase)){throw 'This is the folder of your launcher. Drop only the folder of the car.'}
 if((Exists "$dir\levels.rpf") -or (Exists "$dir\game_scarlett_master.exe")){throw 'This is the folder of the game. Drop only the folder of the car.'}
 $files=@();$sum=[long]0;$todo=New-Object Collections.Generic.Queue[string];$todo.Enqueue($dir)
 while($todo.Count){
  $d=$todo.Dequeue()
  foreach($x in [IO.Directory]::GetDirectories($d)){if(!([IO.File]::GetAttributes($x) -band [IO.FileAttributes]::ReparsePoint)){$todo.Enqueue($x)}}
  foreach($x in [IO.Directory]::GetFiles($d)){
   $i=[IO.FileInfo]$x
   if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   $files+=$i;$sum+=$i.Length
   if($files.Count -gt 5000 -or $sum -gt 3GB){throw 'This folder is too big for one car. Drop only the folder of the car.'}
  }
 }
 $z=[IO.Compression.ZipFile]::Open($to,'Create')
 try{foreach($i in $files){
  $name=$i.FullName.Substring($dir.Length+1).Replace('\','/')
  # of programs only the name comes along, so the card can tell that the mod has them
  if($i.Name -match '\.(exe|dll|asi|cmd|bat|ps1|luau|lua|com|scr|msi|vbs|js|lnk)$'){$null=$z.CreateEntry($name);continue}
  $null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,$i.FullName,$name,'NoCompression')
 }}finally{$z.Dispose()}
}
# Unpacks a .rar or .7z with 7-Zip when you have it, otherwise with the tar of Windows (that one cannot read every kind).
function Unpack($file,$to){
 $null=[IO.Directory]::CreateDirectory($to)
 $seven=@("$env:ProgramFiles\7-Zip\7z.exe","${env:ProgramFiles(x86)}\7-Zip\7z.exe"|Where-Object {Exists $_})
 $tar="$env:SystemRoot\System32\tar.exe"
 $code=1
 $keep=$ErrorActionPreference;$ErrorActionPreference='Continue'
 try{
  if($seven){$null=& $seven[0] x -y -bd -p "-o$to" -- $file 2>&1;$code=$LASTEXITCODE}
  elseif(Exists $tar){$null=& $tar -xf $file -C $to 2>&1;$code=$LASTEXITCODE}
 }finally{$ErrorActionPreference=$keep}
 if($code -ne 0){throw "Windows cannot open this $([IO.Path]::GetExtension($file)) file. Unpack it with 7-Zip (free) and drop the unpacked folder in this window."}
}
# Adds one file or folder, whatever kind of car it is. Gives back what was added.
function AddAny($path,[int]$deep=0,[string]$title=''){
 if(GameRuns){throw 'Close the game and the launcher first.'}
 $item=Get-Item -LiteralPath $path
 if(!$title){$title=if($item.PSIsContainer){$item.Name}else{$item.BaseName}}
 $tmp=Join-Path $here ('temp-'+[guid]::NewGuid().ToString('N'))
 $null=[IO.Directory]::CreateDirectory($tmp)
 try{
  $zip=$path
  if($item.PSIsContainer){$zip="$tmp\car.zip";PackFolder $path $zip}
  elseif($item.Extension -in '.rar','.7z'){Unpack $path "$tmp\x";$zip="$tmp\car.zip";PackFolder "$tmp\x" $zip}
  elseif($item.Extension -ne '.zip'){throw 'Drop a zip, .rar, .7z or an unpacked folder here.'}
  foreach($kind in PackKinds $zip){
   if($kind -eq 'Nested'){
    if($deep){throw 'There is no car in this file.'}
    $z=[IO.Compression.ZipFile]::OpenRead($zip);$n=0;$bad=@();$ok=0
    try{foreach($e in $z.Entries|Where-Object {$_.Name -match '\.(zip|7z|rar)$' -and $_.Length -lt 2GB}|Select-Object -First 10){
     $n++;$f="$tmp\in$n$([IO.Path]::GetExtension($e.Name))"
     [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$f)
     try{AddAny $f 1 ([IO.Path]::GetFileNameWithoutExtension($e.Name));$ok++}catch{$bad+="$($e.Name): $(Friendly $_)"}
    }}finally{$z.Dispose()}
    if(!$ok){throw ($bad -join "`n")}
    foreach($x in $bad){$script:Notes+=$x}
    continue
   }
   if($kind -eq 'Foreign'){
    $c=ConvertReplacer $zip $title "$tmp\own.zip"
    if(!$c){$c=Import-ReplacementZip "$tmp\own.zip"}
    [pscustomobject]@{Id=$c.Id;Name=$c.Name;Updated=$false;Kind='Replacer';Programs=@();Wait=''}
    continue
   }
   if($kind -eq 'Replacer'){
    # more than one car in a zip: each one becomes a zip of its own first
    $z=[IO.Compression.ZipFile]::OpenRead($zip)
    try{
     $many=@($z.Entries|Where-Object Name -eq 'car.dat')
     if($many.Count -gt 1 -and $many.Count -le 20){
      $n=0
      foreach($m in $many){
       $n++;$root=$m.FullName.Replace('\','/') -replace '(files/)?car\.dat$',''
       if(!$root){throw 'The cars in this zip are not in folders of their own. Ask the maker for separate zips.'}
       $o=[IO.Compression.ZipFile]::Open("$tmp\m$n.zip",'Create')
       try{foreach($e in $z.Entries|Where-Object {$_.Name -and $_.FullName.Replace('\','/').StartsWith($root)}){
        $in=$e.Open();$out=$o.CreateEntry($e.FullName.Replace('\','/').Substring($root.Length),'NoCompression').Open()
        try{$in.CopyTo($out)}finally{$out.Dispose();$in.Dispose()}
       }}finally{$o.Dispose()}
       $c=Import-ReplacementZip "$tmp\m$n.zip"
       [pscustomobject]@{Id=$c.Id;Name=$c.Name;Updated=$false;Kind='Replacer';Programs=@();Wait=''}
      }
      continue
     }
    }finally{$z.Dispose()}
    $c=Import-ReplacementZip $zip
    [pscustomobject]@{Id=$c.Id;Name=$c.Name;Updated=$false;Kind='Replacer';Programs=@();Wait=''}
    continue
   }
   if(!$script:Mods){throw 'Pick your launcher folder first. This car goes in there.'}
   if($kind -eq 'Stream'){Import-StreamZip $zip $title;continue}
   foreach($x in AddCar $zip){$x|Add-Member -Force NoteProperty Kind 'Standalone';$x|Add-Member -Force NoteProperty Programs @();$x|Add-Member -Force NoteProperty Wait '';$x}
  }
 }finally{if(Exists $tmp){[IO.Directory]::Delete($tmp,$true)}}
}
# Everything in the "cars" folder next to the app, as a zip, .rar, .7z or unpacked: each one is added once, switched off.
function ImportFolder{
 $script:Notes=@()
 $dir=Join-Path $top 'cars'
 if((GameRuns) -or !(Exists $dir)){return}
 $log=Join-Path $here 'seen.txt'
 $seen=@(if(Exists $log){[IO.File]::ReadAllLines($log)})
 foreach($f in @(Get-ChildItem -LiteralPath $dir|Where-Object {$_.PSIsContainer -or $_.Extension -in '.zip','.rar','.7z'})){
  $size=if($f.PSIsContainer){$q=@(Get-ChildItem -LiteralPath $f.FullName -Recurse -File -ErrorAction SilentlyContinue);if(!$q){continue};"$($q.Count)-$(($q|Measure-Object Length -Sum).Sum)"}else{$f.Length}
  $key="$($f.Name)|$size|$($f.LastWriteTimeUtc.Ticks)"
  if($key -in $seen -or "$($script:Mods)|$key" -in $seen){continue}
  try{
   if($f.Extension -eq '.zip'){
    $kinds=@(PackKinds $f.FullName)
    if(!$script:Mods -and ($kinds -contains 'Standalone' -or $kinds -contains 'Stream')){continue}
    if($kinds.Count -eq 1 -and $kinds[0] -eq 'Standalone' -and (HasNewer $f)){[IO.File]::AppendAllText($log,"$($script:Mods)|$key`r`n");continue}
   }elseif(!$script:Mods){continue}
   $got=@(AddAny $f.FullName)
   $mark=if(@($got|Where-Object Kind -ne 'Replacer')){"$($script:Mods)|$key"}else{$key}
   [IO.File]::AppendAllText($log,"$mark`r`n")
  }catch{$script:Notes+="$($f.Name): $(Friendly $_)"}
 }
}
# Is this car there already, in the same or a newer version than the zip?
function HasNewer($f){
 if($f.Name -notmatch '(\d+\.\d+)'){return $false}
 $zv=VersionOf $matches[1]
 $z=[IO.Compression.ZipFile]::OpenRead($f.FullName)
 try{
  $e=@($z.Entries|Where-Object Name -eq 's21car.json')
  if($e.Count -ne 1 -or $e[0].FullName -notmatch '([^/\\]+)[/\\]s21car\.json$'){return $false}
  $c=$script:Cars|Where-Object Id -eq $matches[1]
  if(!$c -or $c.Broken){return $false}
  $cv=VersionOf $c.Version
  return [bool]($cv -and $zv -and $cv -ge $zv)
 }finally{$z.Dispose()}
}
function SoundOptions($folder){
 $file=Join-Path $folder 'sound.json'
 $cfg=@{volume=0.70}
 if(Exists $file){
  if(([IO.FileInfo]$file).Length -gt 8192){throw 'sound.json too large'}
  $o=[IO.File]::ReadAllText($file)|ConvertFrom-Json
  if(!$o -or $o -isnot [pscustomobject]){throw 'Expected a JSON object'}
  if($null -ne $o.schema -and "$($o.schema)" -ne '1'){throw 'Unsupported sound.json schema'}
  if($null -ne $o.volume){
   if($o.volume -is [string] -or $o.volume -is [bool] -or $o.volume -is [array] -or !([double]$o.volume -gt 0 -and [double]$o.volume -le 1)){throw 'Invalid volume (0 to 1)'}
   $cfg.volume=[double]$o.volume
  }
  if($o.rpm){TestRPM ($o.rpm -join ',');$cfg.rpm=$o.rpm}
  if($o.model){
   if($o.model -notmatch '^[0-9a-f]{16}$'){throw 'Bad model hash'}
   $cfg.model=$o.model.ToUpperInvariant()
  }
 }
 $cfg
}
function CompleteShifts($folder){
 $names=@($script:Shifts|Where-Object {Exists "$folder\$_.wav"})
 if($names.Count -in 0,4){return}
 if($names.Count -ne 2 -or 'dsg1' -notin $names -or 'dsg2' -notin $names){throw 'Incomplete shift sounds'}
 # The legacy gear plug-in requires both downshift slots.
 foreach($n in 'down1','down2'){
  $s=[IO.File]::ReadAllBytes("$folder\dsg1.wav")
  [Array]::Clear($s,44,$s.Length-44)
  [IO.File]::WriteAllBytes("$folder\$n.wav",$s)
 }
}
function AudioCar($id){
 if($id -notmatch '^rep-([A-F0-9]{16})$'){return GetCar $id}
 $path=Join-Path $script:Mods "hazeyloader\replacer-sounds\$id"
 $hash=[IO.File]::ReadAllText("$path\model.txt")
 if($hash -notmatch '^[A-F0-9]{16}$'){throw 'Invalid replacer model'}
 @{Dir=$path;Model="0x$hash";On=$true;Id=$id}
}
function Import-ReplacementZip($path){
 if(GameRuns){throw 'Close the game and launcher first.'}
 $car=Import-Replacement $path
 if(!$car){throw 'Replacer could not be read'}
 $dir=Join-Path $here "sound-library\$($car.Id)"
 $zip=[IO.Compression.ZipFile]::OpenRead($path)
 try{
  $items=@(foreach($e in $zip.Entries){
   if($e.Name){[pscustomobject]@{Path=$e.FullName.Replace('\','/');Size=$e.Length;From=$e}}
  })
  $root=($items|Where-Object Path -match '(^|/)car\.dat$'|Select-Object -First 1).Path -replace '(files/)?car\.dat$',''
  $read={param($e)
   if($e.Size -gt 24MB){throw 'Sound file too large'}
   $inStream=$e.From.Open()
   $reader=[io.binaryreader]::new($inStream)
   try{,$reader.ReadBytes([int]$e.Size)}finally{$reader.Dispose()}
  }
  $tmp=Join-Path $here ('sound-library\stage-'+[guid]::NewGuid().ToString('N'))
  try{
  SavePack $items ($root+'SOUND/') $tmp $read $car.Id
  if(Exists "$tmp\hazey-sound\rpm.txt"){
   $opt=SoundOptions "$tmp\hazey-sound"
   $known=@{animus='DA58F0E6EFC40711';drafter='23C17EE8ED35894A';vstr='FD47A5EC186F2E11';jugular='910B1F8191B0BE04';feroci='096412BE222F408B';banshee='4892BE1F9E76DE37';schafter3='503D4B6178ED53FF';comet7='F061C09618DF81F2';akane='81C17FD1616D25F4'}
   $model=$known[$car.Spawn]
   if(!$model){$model=$opt.model}
   if(!$model -or ($opt.model -and $model -ne $opt.model)){throw 'Provide the correct donor model in sound.json'}
   [io.file]::WriteAllText("$tmp\model.txt",$model)
   $null=PackInfo @{Dir=$tmp;Model="0x$model"}
   if((Exists $dir) -and (SameSound "$dir\hazey-sound" "$tmp\hazey-sound")){[io.directory]::Delete($tmp,$true)}else{
    if(Exists $dir){[io.directory]::Move($dir,$dir+'.previous-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))}
    [io.directory]::Move($tmp,$dir)
   }
  }
  }catch{
   # the car itself is fine, only its sound is not: keep the car and say why
   if(Exists $tmp){[io.directory]::Delete($tmp,$true)}
   $script:Notes+="$($car.Name): added without its sound. $(Friendly $_)"
  }
 }finally{$zip.Dispose()}
 $car
}
function Set-ReplacementSound($id,$enable){
 MustBeClosed
 if($id -notmatch '^[0-9A-F]{16}$'){throw 'Invalid replacement'}
 $key="rep-$id"
 if(!$enable){SetAudio $key $false;return}
 $problem=ViseProblem
 if($problem){throw $problem}
 $car=Read-Replacements|Where-Object Id -eq $id
 if(!$car -or $car.State -ne 'on'){throw 'Enable this replacement first.'}
 $src=Join-Path $here "sound-library\$id"
 $dst=Join-Path $script:Mods "hazeyloader\replacer-sounds\$key"
 foreach($p in (Split-Path (Split-Path $dst)),(Split-Path $dst),$dst){
  if((Exists $p) -and ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Linked sound folder'}
 }
 $root=(Join-Path $script:Base (ViseRoot)).TrimEnd('\')
 if(($car.Spawn -eq 'akane' -and (Exists "$root\scripts\Golf8R_Street_V2.luau")) -or ($car.Spawn -eq 'schafter3' -and (Exists "$root\scripts\S65_W222_V12.luau"))){throw 'A manual engine script already controls this car. Disable it first to avoid double sound.'}
 # this folder only holds the app's own copy of the sound; the pack itself is in sound-library
 foreach($p in @(Get-ChildItem -LiteralPath (Split-Path $dst) -Directory -ErrorAction SilentlyContinue|Where-Object {$_.Name -eq $key -or $_.Name -match "^$key\.old-[0-9a-f]{32}$"})){
  if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked sound folder'}
  [io.directory]::Delete($p.FullName,$true)
 }
 $null=[io.directory]::CreateDirectory("$dst\hazey-sound")
 foreach($file in 'model.txt','hazey-sound\rpm.txt','hazey-sound\sound.json'){
  if(Exists "$src\$file"){[IO.File]::Copy("$src\$file","$dst\$file")}
 }
 foreach($n in ($script:Loops+$script:Shifts+@('pop1','pop2','pop3','turbo','start'))){
  if(Exists "$src\hazey-sound\$n.wav"){[IO.File]::Copy("$src\hazey-sound\$n.wav","$dst\hazey-sound\$n.wav")}
 }
 SetAudio $key $true
}
# Turns the sound off of replacers that are not in the game any more, for example after Restore or when another app took them out.
function Sync-ReplacementSound{
 if(!$script:Mods -or !(Get-ReplacementGame) -or (GameRuns)){return}
 $on=@((SoundIndex).ids|Where-Object {$_ -match '^rep-[0-9A-F]{16}$'})
 if(!$on){return}
 $cars=@(Read-Replacements)
 foreach($key in $on){
  $c=$cars|Where-Object Id -eq $key.Substring(4)
  if(!$c -or $c.State -notin 'on','part'){SetAudio $key $false}
 }
}
function Remove-ReplacementCar($id){
 if(GameRuns){throw 'Close the game and launcher first.'}
 if($script:Mods -and "rep-$id" -in (SoundIndex).ids){Set-ReplacementSound $id $false}
 foreach($d in @(Get-ReplacementFolders $id)){Bin $d}
 if($id -match '^[0-9A-F]{16}$'){Bin (Join-Path $here "sound-library\$id")}
}
# The newer version of a car that is on. Its sound goes off first and comes back with the new version.
function Renew-Replacement($id){
 $c=Read-Replacements|Where-Object Id -eq $id
 if(!$c -or !$c.Newer){throw 'There is no newer version of this car here.'}
 $new=$c.Newer.Id
 $sound=$script:Mods -and "rep-$id" -in (SoundIndex).ids
 if($sound){Set-ReplacementSound $id $false}
 try{Update-Replacement $c.Spawn}catch{if($sound){Set-ReplacementSound $id $true};throw}
 if($sound -and (Exists "$here\sound-library\$new\hazey-sound\rpm.txt")){Set-ReplacementSound $new $true}
}
