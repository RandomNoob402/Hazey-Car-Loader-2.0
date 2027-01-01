# The part of Hazey Car Loader that turns replacement cars on and off in game version 1.0.2.1.
# It only changes files in your game folder: three game files, plus its own folder "Hazey Car Loader data" for the backup.
# Outside of that it reads the cars you give it, the old car folder you pick to uninstall, and the backup in folders named after those cars next to the app. It remembers your game folder in game-folder.txt next to this script.
# It does not use the internet.
param([ValidateSet('Window','List','Set','Restore','Add','OldBackup','Update','Uninstall')][string]$Do='Window',[string]$GameFolder='',[string[]]$Cars=@(),[string]$File='')
$ErrorActionPreference='Stop'
$here=$PSScriptRoot; $top=Split-Path $here -Parent; $note=Join-Path $here 'game-folder.txt'
$names='levels.rpf','packs.rpf','data\ttdb\vehicles\ttdb_vehicles.ttpf'; $sizes=76155065056,4798213264,195418624
$sha=[Security.Cryptography.SHA256]::Create(); $script:Game=$null; $script:List=@(); $script:Need=$null; $script:Hint=''
$lights=74051023232,73902762624,73902819280,74050979856,72323080192,72477467168 # light dots in levels.rpf: other mods can change these too, and the cars also work without them
function Hash([byte[]]$b){ [BitConverter]::ToString($sha.ComputeHash($b)) }

# ---- game folder
function IsGame($p){ try{ [IO.File]::Exists([IO.Path]::Combine($p,$names[0])) -and [IO.File]::Exists([IO.Path]::Combine($p,$names[1])) }catch{ $false } }
# The folder you pick may also be the one above the game, one inside it, or your launcher's folder: the game is looked for from there. This only reads.
function FindGame($p){
  $p=[IO.Path]::GetFullPath($p); if([IO.File]::Exists($p)){ $p=[IO.Path]::GetDirectoryName($p) }; if(IsGame $p){ return $p }
  $up=$p; for($i=0;$i -lt 3;$i++){ $up=[IO.Path]::GetDirectoryName($up); if(!$up){ break }; if(IsGame $up){ return $up } }
  foreach($d in $p,[IO.Path]::GetDirectoryName($p)){ if(!$d){ continue } # launchers write the game folder down in one of these
    foreach($f in 'game-dir.txt','lmb.toml'){ $t=[IO.Path]::Combine($d,$f); if(![IO.File]::Exists($t)){ continue }; try{ $x=[IO.File]::ReadAllText($t) }catch{ continue }
      if($f -eq 'lmb.toml'){ if($x -notmatch '(?m)^\s*game_dir\s*=\s*(''([^''\r\n]+)''|"([^"\r\n]+)")'){ continue }; $x=if($Matches[2]){ $Matches[2] }else{ $Matches[3].Replace('\\','\') } }
      $x=$x.Trim().Trim('"'); if(!$x){ continue }; foreach($g in $x,"$x\game",$(try{ [IO.Path]::GetDirectoryName($x) }catch{})){ if($g -and (IsGame $g)){ return $g } } } }
  $look=@($p); $seen=0
  for($deep=0;$deep -lt 3 -and $look;$deep++){ $next=New-Object Collections.Generic.List[string]
    foreach($d in $look){ try{ $sub=[IO.Directory]::GetDirectories($d) }catch{ continue }
      foreach($x in $sub){ if(++$seen -gt 4000){ break }; try{ if([IO.File]::GetAttributes($x) -band [IO.FileAttributes]::ReparsePoint){ continue } }catch{ continue }; $next.Add($x) } }
    $hit=@($next | Where-Object { IsGame $_ })
    if($hit.Count -gt 1){ throw "There is more than one game in this folder. Pick the one you play:`n`n$($hit -join "`n")" }
    if($hit){ return $hit[0] }; $look=$next.ToArray() }
  $launcher=@('larp.exe','vodka.exe','larp-launcher.exe' | Where-Object { [IO.File]::Exists([IO.Path]::Combine($p,$_)) }).Count
  $up=[IO.Path]::GetDirectoryName($p); if($launcher -and $up){ $hit=@(try{ [IO.Directory]::GetDirectories($up) }catch{}) | Where-Object { IsGame $_ }; if(@($hit).Count -eq 1){ return @($hit)[0] } } # the game next to the launcher
  $here2=@($names[0],$names[1] | Where-Object { [IO.File]::Exists([IO.Path]::Combine($p,$_)) }); $twice=@($names[0],$names[1] | Where-Object { [IO.File]::Exists([IO.Path]::Combine($p,"$_.rpf")) })
  if($twice){ throw "Windows hides a part of the file name here: the file is called $($twice[0]).rpf. Rename it to $($twice[0]) and try again.`n`nYou picked: $p" }
  if($here2.Count -eq 1){ $gone=@($names[0],$names[1] | Where-Object { $_ -ne $here2[0] })[0]; throw "$($here2[0]) is in this folder, but $gone is not. Your game is not complete.`n`nYou picked: $p" }
  $what=if($launcher){ 'This looks like the folder of your launcher.' }else{ 'The game is not in this folder.' }
  throw "$what`n`nYou picked: $p`n`nPick the file levels.rpf, or the folder it is in. Can't find it? Search for levels.rpf in Windows Explorer." }
function SetGame($p){
  $g=FindGame $p
  $script:Game=[IO.Path]::GetFullPath($g).TrimEnd('\'); CheckVersion; [IO.File]::WriteAllText($note,$script:Game) }
function NoLink($p){ if((Test-Path -LiteralPath $p) -and ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint)){ throw "This is a link to another place, so it is not touched: $p" } }
function CheckVersion{ if(!$script:Game){ throw 'Pick your game folder first.' }; if(!(IsGame $script:Game)){ throw "The game folder is not there any more: $($script:Game)" }
  for($i=0;$i -lt 3;$i++){ $f=Join-Path $script:Game $names[$i]; NoLink $f; if(!(Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).Length -ne $sizes[$i]){ throw 'Your game files are not version 1.0.2.1. These cars only work with that version. Nothing was changed.' } } }
function DataFolder{ $d=Join-Path $script:Game 'Hazey Car Loader data'; NoLink $d; if(!(Test-Path -LiteralPath $d)){ try{ $null=[IO.Directory]::CreateDirectory($d) }catch{ throw (Denied $script:Game) } }; $d }
function Halfway{ $script:Game -and (Test-Path -LiteralPath (Join-Path $script:Game 'Hazey Car Loader data\busy.txt')) }
$script:RunNames=@()
function GameRuns{ [bool](Get-Process -Name (@('loserways','vodka*','larp*','game_scarlett_master','tequila*','ramzes*','insaneramzes*')+$script:RunNames) -ErrorAction SilentlyContinue) }

# ---- cars
function ReadCar($f){
  $s=[IO.File]::OpenRead($f)
  try{
    $bad='This is not a car for this app, or the file is damaged. Download it again.'; if($s.Length -lt 100){ throw $bad }
    $s.Position=$s.Length-32; $e=New-Object byte[] 32; $null=$s.Read($e,0,32); $s.Position=0; $all=New-Object byte[] ($s.Length-32); $n=0; while($n -lt $all.Length){ $n+=$s.Read($all,$n,$all.Length-$n) }
    $id=Hash $all; if($id -ne [BitConverter]::ToString($e)){ throw $bad }
    $r=New-Object IO.BinaryReader((New-Object IO.MemoryStream(,$all))); if([Text.Encoding]::ASCII.GetString($r.ReadBytes(8)) -ne 'AUTOPAK1'){ throw $bad }
    $t={ [Text.Encoding]::UTF8.GetString($r.ReadBytes($r.ReadInt32())) }; $c=[pscustomobject]@{Id=$id.Replace('-','').Substring(0,16);Name=(& $t);Auto=(& $t);Spawn=(& $t);File=$f;Folder=(Split-Path $f -Parent);Time=[IO.File]::GetLastWriteTimeUtc($f);State='off';Parts=$null;Newer=$null}
    $map=@(); $n=$r.ReadInt32(); for($i=0;$i -lt $n;$i++){ $q=& $t; $z=$r.ReadInt64(); $k=[Array]::IndexOf($names,$q.ToLowerInvariant()); if($k -lt 0){ throw "This car wants to change a file that is not allowed: $q" }; if($sizes[$k] -ne $z){ throw 'This car is made for another game version.' }; $map+=$k }
    $l=New-Object Collections.ArrayList; $n=$r.ReadInt32()
    for($i=0;$i -lt $n;$i++){ $k=$map[$r.ReadInt32()]; $o=$r.ReadInt64(); $z=$r.ReadInt32(); $u=[BitConverter]::ToString($r.ReadBytes(32)); $w=[BitConverter]::ToString($r.ReadBytes(32)); $p=$r.BaseStream.Position
      if($null -eq $k -or $z -lt 1 -or $o -lt 0 -or $o+$z -gt $sizes[$k] -or $p+$z -gt $all.Length){ throw $bad }; $null=$l.Add([pscustomobject]@{Key="$k|$o|$z";F=$k;At=$o;Size=$z;Old=$u;New=$w;Pos=$p}); $r.BaseStream.Position=$p+$z }
    if($r.BaseStream.Position -ne $all.Length){ throw $bad }; $c.Parts=$l; $c } finally { $s.Close() } }
function Part($file,$pos,$size,$hash){ $s=[IO.File]::OpenRead($file); try{ $s.Position=$pos; $b=New-Object byte[] $size; $n=0; while($n -lt $size){ $k=$s.Read($b,$n,$size-$n); if($k -le 0){ throw 'File is too short.' }; $n+=$k } } finally { $s.Close() }; if((Hash $b) -ne $hash){ throw "This file is damaged: $file. Nothing was changed." }; ,$b }
function ReadShared{ # blocks that two cars share, already combined (light dots of the S65 and the M5 E39)
  $r=New-Object IO.BinaryReader([IO.File]::OpenRead((Join-Path $here 'shared.dat')))
  try{ $null=$r.ReadBytes(8); $n=$r.ReadInt32(); for($i=0;$i -lt $n;$i++){ $f=$r.ReadInt32();$o=$r.ReadInt64();$z=$r.ReadInt32();$c=$r.ReadInt32(); $from=@(for($j=0;$j -lt $c;$j++){ [BitConverter]::ToString($r.ReadBytes(32)) }); $h=[BitConverter]::ToString($r.ReadBytes(32)); $d=$r.ReadBytes($z); if((Hash $d) -ne $h){ throw 'The app is damaged. Download it again.' }; [pscustomobject]@{Key="$f|$o|$z";From=(($from|Sort-Object) -join '+');New=$h;Data=$d} } } finally { $r.Close() } }
$script:Shared=@(ReadShared); $script:Known=@{}
function Loose($p){ $p.F -eq 0 -and $p.At -in $lights }
function ReadGame($part,$open){ $s=$open[$part.F]; $b=New-Object byte[] $part.Size; $s.Position=$part.At; $n=0; while($n -lt $part.Size){ $k=$s.Read($b,$n,$part.Size-$n); if($k -le 0){ throw 'Could not read the whole game file.' }; $n+=$k }; ,$b }
# Why Windows says no, and what helps. Running as administrator does not help when the file itself may not be changed.
function Denied($p){
  $me=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if(!$me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){ return "Windows does not allow changes in $p. Right-click `"Hazey Car Loader.cmd`" and choose Run as administrator." }
  "Windows does not allow changes in $p. You already run this app as administrator, so the file itself is locked. Right-click it, choose Properties, untick Read-only, and look at the Security tab: your account needs Modify. If that is right, a protection program stops the change: its history shows it."
}
# A game file marked Read-only cannot be changed, also not by an administrator: that mark is taken off when you turn a car on or off.
function Unlock($f){ $a=[IO.File]::GetAttributes($f); if($a -band [IO.FileAttributes]::ReadOnly){ [IO.File]::SetAttributes($f,($a -bxor [IO.FileAttributes]::ReadOnly)) } }
# Ask Windows for the process names only. Never terminate or restart processes.
function Get-FileUsers([string]$path){
 try{
  if(-not ('Hazey.LockInfo' -as [type])){
   Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
namespace Hazey {
 public static class LockInfo {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  struct Entry {
   public int pid;
   public System.Runtime.InteropServices.ComTypes.FILETIME started;
   [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string app;
   [MarshalAs(UnmanagedType.ByValTStr, SizeConst=64)] public string service;
   public uint type, status, session;
   public int restartable;
  }
  [DllImport("rstrtmgr.dll",CharSet=CharSet.Unicode)]
  static extern int RmStartSession(out uint session,uint flags,StringBuilder key);
  [DllImport("rstrtmgr.dll",CharSet=CharSet.Unicode)]
  static extern int RmRegisterResources(uint session,uint count,string[] names,uint p,IntPtr processes,uint s,IntPtr services);
  [DllImport("rstrtmgr.dll")]
  static extern int RmGetList(uint session,out uint needed,ref uint count,[In,Out] Entry[] entries,ref uint reason);
  [DllImport("rstrtmgr.dll")]
  static extern int RmEndSession(uint session);
  public static int[] Query(string file){
   var ids=new List<int>();
   uint session;
   if(RmStartSession(out session,0,new StringBuilder(33))!=0)return ids.ToArray();
   try{
    if(RmRegisterResources(session,1,new[]{file},0,IntPtr.Zero,0,IntPtr.Zero)!=0)return ids.ToArray();
    uint n=0,count=0,reason=0;
    if(RmGetList(session,out n,ref count,null,ref reason)!=234 || n>512)return ids.ToArray();
    var entries=new Entry[n];count=n;
    if(RmGetList(session,out n,ref count,entries,ref reason)==0)
      for(int i=0;i<count;i++)ids.Add(entries[i].pid);
   }finally{RmEndSession(session);}
   return ids.ToArray();
  }
 }
}
'@
  }
  foreach($procId in [Hazey.LockInfo]::Query($path)){
   $proc=Get-Process -Id $procId -ErrorAction SilentlyContinue
   if($proc){ "$($proc.ProcessName) (PID $procId)" }
  }
 }catch{ return }
}
$script:LastFileProblem=''
function Get-LastFileProblem { $script:LastFileProblem }
function OpenGame([bool]$write){
 $mode=if($write){'exclusive read/write'}else{'read'}
 for($attempt=0;$attempt -lt 6;$attempt++){
  $open=@{}
  try{
   for($i=0;$i -lt $names.Count;$i++){
    $f=Join-Path $script:Game $names[$i]
    if($write){ Unlock $f }
    $open[$i]=if($write){ [IO.File]::Open($f,'Open','ReadWrite','None') }else{ [IO.File]::Open($f,'Open','Read','ReadWrite') }
   }
   if($write){$script:LastFileProblem=''}
   return $open
  }catch{
   $err=$_.Exception.GetBaseException()
   foreach($s in $open.Values){$s.Dispose()}
   $code=$err.HResult -band 65535
   $locked=$err -is [IO.IOException] -and $code -in 32,33
   if($locked -and $attempt -lt 5){Start-Sleep -Milliseconds (150*($attempt+1));continue}
   $reason=if($locked){
    $users=@(Get-FileUsers $f | Select-Object -Unique -First 4)
    if($users){"Windows reports an open file handle: "+($users -join ', ')+". Close the relevant app normally and retry."}
    else{"Windows reported a sharing conflict but did not identify an app. In Resource Monitor > CPU > Associated Handles, search for "+[IO.Path]::GetFileName($f)+"."}
   }elseif($err -is [UnauthorizedAccessException]){
    (Denied $names[$i])+' Check that your account has Modify permission on the file.'
   }elseif($err -is [IO.FileNotFoundException] -or $err -is [IO.DirectoryNotFoundException]){
    'File missing. Use Find game to check the selected folder.'
   }else{
    ($err.Message.Replace($script:Game,'[game]') -replace '(?i)[a-z]:\\Users\\[^\\]+','[user]')
   }
   $script:LastFileProblem="Cannot open $($names[$i]) for $mode ($($err.GetType().Name), 0x$($err.HResult.ToString('X8'))). $reason"
   throw $script:LastFileProblem
  }
 }
}


# Cars that someone put in the "cars" folder, as a zip or unzipped. Each one is copied once to the app's own folder in the game folder.
function ImportCars{ $script:Bad=@() }
function Refresh($open){
  if(!$open){ ImportCars }
  $dirs=@(Join-Path $here 'replacers'); if($script:Game){ $dirs+=Join-Path $script:Game 'Hazey Car Loader data\cars' }; $found=@{}; $script:Skipped=@($script:Bad)
  foreach($d in $dirs){ if(Test-Path -LiteralPath $d){ foreach($m in Get-ChildItem -LiteralPath $d -Directory){ $f=Join-Path $m.FullName 'car.dat'; if(!(Test-Path -LiteralPath $f)){ continue }
    try{ $t="$f|$((Get-Item -LiteralPath $f).LastWriteTimeUtc.Ticks)"; if(!$script:Known[$t]){ $script:Known[$t]=ReadCar $f }; $c=$script:Known[$t]; if(!$found[$c.Id]){ $found[$c.Id]=$c } }catch{ $script:Skipped+="$($m.Name): $($_.Exception.Message)" } } } }
  $script:Now=@{}; $script:AllCars=@($found.Values); $own=!$open
  if($script:Game -and $found.Count){ if($own){ CheckVersion; $open=OpenGame $false }; try{ foreach($c in $script:AllCars){ foreach($p in $c.Parts){ if(!$script:Now[$p.Key]){ $script:Now[$p.Key]=Hash (ReadGame $p $open) } } } } finally { if($own){ foreach($s in $open.Values){ $s.Close() } } } }
  $script:Ours=@{}; foreach($c in $script:AllCars){ foreach($p in $c.Parts){ $script:Ours[$p.Key+$p.New]=1; $script:Ours[$p.Key+$p.Old]=1 } }; foreach($j in $script:Shared){ $script:Ours[$j.Key+$j.New]=1 }
  foreach($c in $script:AllCars){ $on=0;$off=0;$odd=0;$ver=0; if($script:Game){ foreach($p in $c.Parts){ if(Loose $p){ continue }; $h=$script:Now[$p.Key]; if($h -eq $p.Old){ $off++ } elseif($h -eq $p.New -or @($script:Shared | Where-Object { $_.Key -eq $p.Key -and $_.New -eq $h -and $_.From.Contains($p.New) }).Count){ $on++ } elseif(!$script:Ours[$p.Key+$h]){ $odd++ }else{ $ver++ } } }
    $all=$on+$off+$odd+$ver; $c.State=if(!$script:Game -or $off -eq $all){'off'}elseif($on -eq $all){'on'}elseif($on -gt $all/2 -and $odd -lt 5){'part'}elseif($odd){'other'}else{'off'} }
  # two versions of a car share many blocks: if one is completely in the game, the other one is off
  foreach($c in $script:AllCars){ if($c.State -eq 'part' -and @($script:AllCars | Where-Object { $_.Spawn -eq $c.Spawn -and $_.State -eq 'on' }).Count){ $c.State='off' } }
  $script:List=@($script:AllCars | Group-Object { $_.Name+'|'+$_.Spawn } | ForEach-Object { $x=@($_.Group | Where-Object { $_.State -in 'on','part' }); if($x){ $x | Sort-Object State | Select-Object -First 1 }else{ $_.Group | Sort-Object Time -Descending | Select-Object -First 1 } } | Sort-Object Name)
  # an older version of a car is on and a newer one was added: the window offers the update
  foreach($c in $script:AllCars){ $c.Newer=$null }; foreach($c in $script:List){ if($c.State -in 'on','part'){ $c.Newer=$script:AllCars | Where-Object { $_.Id -ne $c.Id -and $_.Name -eq $c.Name -and $_.Spawn -eq $c.Spawn -and $_.State -notin 'on','part' -and $_.Time -gt $c.Time } | Sort-Object Time -Descending | Select-Object -First 1 } } }

# ---- changes. The backup is made and checked first, everything written is read back.
function BackupFile($c){ Join-Path (DataFolder) "backup\$($c.Id).dat" }
function Original($part,$open){ # the original bytes of one part: from the game if it is still original there, otherwise from a backup
  if($script:Now[$part.Key] -eq $part.Old){ return ,(ReadGame $part $open) }
  foreach($c in $script:AllCars){ $b=BackupFile $c; if(Test-Path -LiteralPath $b){ $at=0; foreach($p in $c.Parts){ if($p.Key -eq $part.Key -and $p.Old -eq $part.Old){ if(!(Loose $p)){ return ,(Part $b $at $p.Size $p.Old) }; try{ return ,(Part $b $at $p.Size $p.Old) }catch{} }; $at+=$p.Size } } }
  return $null }
# The backup that a car's own installer made is in the folder the car was installed from. It is checked and copied to the app's own backup.
function OldBackup($c,$dir,[string]$file){
  $b=BackupFile $c; $null=[IO.Directory]::CreateDirectory((Split-Path $b -Parent))
  $where=if($file){ @($file) }else{ foreach($k in @($dir,(Join-Path $dir 'backup'),(Join-Path $dir "$($c.Name -replace '^2025 ','')\backup"))){ Join-Path $k 'originals.dat' } }
  foreach($f in $where){ if(!(Test-Path -LiteralPath $f)){ continue }
    $size=[long]0; foreach($p in $c.Parts){ $size+=$p.Size }; $all=[IO.File]::ReadAllBytes($f)
    if($all.Length -ne $size+12 -or [Text.Encoding]::ASCII.GetString($all,0,8) -ne 'AUTOBAK1' -or [BitConverter]::ToInt32($all,8) -ne $c.Parts.Count){ throw "The backup in that folder does not belong to the $($c.Name), or it is another version. Nothing was changed." }
    $w=[IO.File]::Create("$b.new"); try{ $w.Write($all,12,$size); $w.Flush($true) } finally { $w.Close() }
    $at=0; foreach($p in $c.Parts){ if(Loose $p){ try{ $null=Part "$b.new" $at $p.Size $p.Old }catch{} }else{ $null=Part "$b.new" $at $p.Size $p.Old }; $at+=$p.Size }
    if(Test-Path -LiteralPath $b){ [IO.File]::Delete($b) }; [IO.File]::Move("$b.new",$b); $script:Need=$null; return }
  throw 'There is no backup in that folder. Pick the folder you installed this car from. Nothing was changed.' }
# Looks for that backup without asking: in the cars folder and in folders with the name of the car next to this app. Other folders are not opened.
function FindBackup($c){
  $n=$c.Name -replace '^2025 ',''; $l=@(Join-Path (Split-Path $top -Parent) 'backup\originals.dat'); $o=$top+'\cars'
  for($i=0;$i -lt 4 -and $o;$i++){ foreach($x in '',' (by hazey)',' (by hazey) (1)',' (by hazey) (2)'){ $l+="$o\$n$x\backup\originals.dat"; $l+="$o\$n$x\$n\backup\originals.dat" }; $o=if($i){ Split-Path $o -Parent }else{ Split-Path $top -Parent } }
  foreach($f in $l){ if(Test-Path -LiteralPath $f){ try{ OldBackup $c '' $f; return }catch{} } } }
function NoBackup($c){ $script:Need=$c; throw "$($c.Name) was put in your game by its own installer, so the backup is in the folder you installed it from. Click More > `"Import previous backup...`" and pick originals.dat in its backup folder, or run `"2 Uninstall`" in that folder. Nothing was changed." }
function Change([string[]]$ids){
  $script:Need=$null; $script:Hint=''
  if(GameRuns){ throw 'Close the game and the launcher first. Nothing was changed.' }; CheckVersion; if(Halfway){ throw 'The last change stopped halfway. Click Restore first.' }
  $open=OpenGame $true
  try{
    Refresh $open; $want=@($script:AllCars | Where-Object { $_.Id -in $ids }); $had=@($script:AllCars | Where-Object { $_.State -in 'on','part' })
    foreach($c in @($had)+@($want | Where-Object { $_.State -in 'on','part' })){ if(!(Test-Path -LiteralPath (BackupFile $c))){ FindBackup $c } }
    $twice=@($want | Group-Object Spawn | Where-Object { $_.Count -gt 1 }); if($twice){ throw "$(($twice[0].Group | ForEach-Object Name) -join ' and ') replace the same car. Turn one of them off." }
    $goal=@{}; foreach($c in $want){ foreach($p in $c.Parts){ if(!$goal[$p.Key]){ $goal[$p.Key]=@{Part=$p;New=@();Cars=@()} }; if($p.New -notin $goal[$p.Key].New){ $goal[$p.Key].New+=$p.New }; $goal[$p.Key].Cars+=$c } }
    foreach($g in $goal.Values){ if($g.New.Count -gt 1){ $k=($g.New | Sort-Object) -join '+'; $j=$script:Shared | Where-Object { $_.Key -eq $g.Part.Key -and $_.From -eq $k } | Select-Object -First 1; if(!$j){ throw "$(($g.Cars | ForEach-Object Name) -join ' and ') cannot be used together." }; $g.End=$j.New; $g.Data=$j.Data }else{ $g.End=$g.New[0] } }
    $todo=New-Object Collections.ArrayList; $other="was changed by something else: another mod, or an older version of this car. Did you use `"1 Install`" before? Then click Settings > `"Uninstall old replacement...`" and pick that OLD folder. Nothing was changed."
    foreach($c in $want){ foreach($p in $c.Parts){ if(!$script:Ours[$p.Key+$script:Now[$p.Key]]){ if(!(Loose $p)){ throw "The $($c.Auto) $other" }; $goal[$p.Key].Done=$true; $script:Hint='Another mod already changed the light dots, so that part was left alone. The car works, but you may see a few loose dots near the lamps.' } } }
    foreach($c in $had){ foreach($p in $c.Parts){ if($goal[$p.Key]){ continue }; $h=$script:Now[$p.Key]; if($h -eq $p.Old){ continue }; if(!$script:Ours[$p.Key+$h]){ if(Loose $p){ continue }; throw "The $($c.Auto) $other" }
      $d=Original $p $open; if($null -eq $d){ NoBackup $c }; $null=$todo.Add(@{Part=$p;End=$p.Old;Data=$d}); $goal[$p.Key]=@{Done=$true} } }
    # backup and a copy of each car that goes on
    foreach($c in $want){ $b=BackupFile $c; $null=[IO.Directory]::CreateDirectory((Split-Path $b -Parent)); $ok=$false; if(Test-Path -LiteralPath $b){ try{ $at=0; foreach($p in $c.Parts){ $null=Part $b $at $p.Size $p.Old; $at+=$p.Size }; $ok=$true }catch{} }
      if(!$ok){ $w=[IO.File]::Create("$b.new"); try{ foreach($p in $c.Parts){ $d=Original $p $open; if($null -eq $d){ if(!(Loose $p)){ NoBackup $c }; $goal[$p.Key].Done=$true; $d=New-Object byte[] $p.Size }; $w.Write($d,0,$p.Size) }; $w.Flush($true) } finally { $w.Close() }
        $at=0; foreach($p in $c.Parts){ if(!((Loose $p) -and $goal[$p.Key].Done)){ $null=Part "$b.new" $at $p.Size $p.Old }; $at+=$p.Size }; if(Test-Path -LiteralPath $b){ [IO.File]::Delete($b) }; [IO.File]::Move("$b.new",$b) }
      KeepCar $c }
    foreach($c in $want){ foreach($p in $c.Parts){ $g=$goal[$p.Key]; if($g.Done -or $script:Now[$p.Key] -eq $g.End){ continue }; if(!$g.Data){ $g.Data=Part $c.File $p.Pos $p.Size $p.New }; $null=$todo.Add(@{Part=$p;End=$g.End;Data=$g.Data}); $g.Done=$true } }
    WriteAll $todo $open
    Refresh $open } finally { foreach($s in $open.Values){ $s.Close() } } }
function NewIds([string[]]$spawns){ @($script:List | Where-Object { $_.State -in 'on','part' } | ForEach-Object { if($_.Spawn -in $spawns -and $_.Newer){ $_.Newer.Id }else{ $_.Id } }) } # what is on now, with the newer version of these cars
function WriteAll($todo,$open){
  if(!$todo.Count){ return }; $busy=Join-Path (DataFolder) 'busy.txt'; foreach($t in $todo){ $t.Before=ReadGame $t.Part $open }; [IO.File]::WriteAllText($busy,'A change is running, or it stopped halfway. Open the app and click Restore.')
  try{ foreach($t in $todo){ $s=$open[$t.Part.F]; $s.Position=$t.Part.At; $s.Write($t.Data,0,$t.Part.Size) }; foreach($s in $open.Values){ $s.Flush($true) }
    foreach($t in $todo){ if((Hash (ReadGame $t.Part $open)) -ne $t.End){ throw 'The written data does not match.' } } }
  catch{ $e=$_.Exception.Message; foreach($t in $todo){ $s=$open[$t.Part.F]; $s.Position=$t.Part.At; $s.Write($t.Before,0,$t.Part.Size) }; foreach($s in $open.Values){ $s.Flush($true) }; [IO.File]::Delete($busy); throw "Writing failed, everything was put back as it was. $e" }
  [IO.File]::Delete($busy) }
function Restore{ # after a change that stopped halfway: put back every original from the backups
  if(GameRuns){ throw 'Close the game and the launcher first. Nothing was changed.' }; CheckVersion; $open=OpenGame $true
  try{ Refresh $open; $seen=@{}; $todo=New-Object Collections.ArrayList
    foreach($c in $script:AllCars){ $b=BackupFile $c; if(!(Test-Path -LiteralPath $b)){ continue }; $at=0; foreach($p in $c.Parts){ if(!$seen[$p.Key] -and $script:Now[$p.Key] -ne $p.Old){ $d=if(Loose $p){ try{ ,(Part $b $at $p.Size $p.Old) }catch{ $null } }else{ ,(Part $b $at $p.Size $p.Old) }; if($null -ne $d){ $null=$todo.Add(@{Part=$p;Data=$d}); $seen[$p.Key]=1 } }else{ $seen[$p.Key]=1 }; $at+=$p.Size } }
    foreach($t in $todo){ $s=$open[$t.Part.F]; $s.Position=$t.Part.At; $s.Write($t.Data,0,$t.Part.Size) }; foreach($s in $open.Values){ $s.Flush($true) }
    foreach($t in $todo){ if((Hash (ReadGame $t.Part $open)) -ne $t.Part.Old){ throw 'The written data does not match. Click Restore again.' } }
    [IO.File]::Delete((Join-Path (DataFolder) 'busy.txt')); Refresh $open } finally { foreach($s in $open.Values){ $s.Close() } } }
# Uninstall with the old folder of a car: the folder with "1 Install" and "backup" in it. Every original in that backup is checked before anything is written.
function OldCar($dir){ # finds the car and its backup in the folder that was picked
  $dir=$dir.TrimEnd('\'); $l=@($dir); if((Split-Path $dir -Leaf) -in 'backup','files'){ $l+=Split-Path $dir -Parent }; $l+=@(Get-ChildItem -LiteralPath $dir -Directory | ForEach-Object FullName)
  $m=@($l | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'backup\originals.dat') }); if(!$m){ throw 'There is no backup in this folder. Pick the folder where you clicked "1 Install" for this car: it has a "backup" folder in it. Nothing was changed.' }
  if($m.Count -gt 1){ throw 'There is more than one car in this folder. Pick the folder of one car. Nothing was changed.' }
  $f=Join-Path $m[0] 'files\car.dat'; if(!(Test-Path -LiteralPath $f)){ throw 'The file "files\car.dat" is missing in this folder, so the app does not know which car the backup is for. Nothing was changed.' }
  $c=ReadCar $f; $size=[long]12; foreach($p in $c.Parts){ $size+=$p.Size }; $b=Join-Path $m[0] 'backup\originals.dat'; $s=[IO.File]::OpenRead($b)
  try{ $h=New-Object byte[] 12; $null=$s.Read($h,0,12); if($s.Length -ne $size -or [Text.Encoding]::ASCII.GetString($h,0,8) -ne 'AUTOBAK1' -or [BitConverter]::ToInt32($h,8) -ne $c.Parts.Count){ throw "The backup in this folder does not belong to this version of the $($c.Name). Nothing was changed." } } finally { $s.Close() }
  [pscustomobject]@{Car=$c;Backup=$b;Folder=$m[0]} }
function Uninstall($old){
  if(GameRuns){ throw 'Close the game and the launcher first. Nothing was changed.' }; CheckVersion; if(Halfway){ throw 'The last change stopped halfway. Click Restore first.' }; $c=$old.Car; $script:Hint=''
  $open=OpenGame $true
  try{ Refresh $open; $rest=@($script:AllCars | Where-Object { $_.State -in 'on','part' -and $_.Spawn -ne $c.Spawn }); $todo=New-Object Collections.ArrayList; $at=[long]12; $mine=@{}; $kept=0
    foreach($p in $c.Parts){ $mine[$p.Key]=1; $d=$null; try{ $d=Part $old.Backup $at $p.Size $p.Old }catch{ if(!(Loose $p)){ throw 'The backup in this folder is damaged. Nothing was changed.' } }; $at+=$p.Size; $h=Hash (ReadGame $p $open); $end=$p.Old
      foreach($o in $rest){ foreach($q in $o.Parts){ if($q.Key -eq $p.Key){ $end=$q.New; $d=Part $o.File $q.Pos $q.Size $q.New } } } # another car that is on uses this part too: that car keeps it
      if($h -eq $end){ continue }; $known=$h -eq $p.New -or $h -eq $p.Old -or $script:Ours[$p.Key+$h]
      if((Loose $p) -and (!$known -or $null -eq $d)){ $kept++; continue }; $null=$todo.Add(@{Part=$p;End=$end;Data=$d}) }
    # parts that only another version of this car changed
    foreach($v in $script:AllCars){ if($v.Spawn -ne $c.Spawn){ continue }; foreach($p in $v.Parts){ if($mine[$p.Key]){ continue }; $mine[$p.Key]=1; if($script:Now[$p.Key] -eq $p.Old -or (Loose $p)){ continue }; $d=Original $p $open; if($null -eq $d){ throw "Another version of the $($c.Name) is in your game. Pick the folder you installed that version from. Nothing was changed." }; $null=$todo.Add(@{Part=$p;End=$p.Old;Data=$d}) } }
    if($todo.Count){ try{ $null=AddCar $old.Folder }catch{ if($_.Exception.Message -notlike '*already in the list*'){ throw } }; OldBackup $c '' $old.Backup } # the app keeps the checked backup, so Restore works if your PC turns off now
    WriteAll $todo $open; Refresh $open
    $script:Hint=if($todo.Count){ "Done: the original $($c.Auto) is back. $($todo.Count) parts were put back and checked." }else{ "The $($c.Name) was not in your game any more. There was nothing to put back." }
    if($kept){ $script:Hint+=' Another mod changed the light dots, so that part was left alone.' } } finally { foreach($s in $open.Values){ $s.Close() } } }
function KeepCar($c){ $d=Join-Path (DataFolder) "cars\$($c.Id)"; if(Test-Path -LiteralPath (Join-Path $d 'car.dat')){ return }; $null=[IO.Directory]::CreateDirectory($d); foreach($n in 'preview.jpg','info.txt','car.dat'){ $f=Join-Path $c.Folder $n; if(Test-Path -LiteralPath $f){ [IO.File]::Copy($f,(Join-Path $d $n),$true) } } }
function AddCar($f){ # a zip or folder made by hazey; only the car, the photo and the credits are taken out of it
  $tmp=Join-Path $here ('import-'+[guid]::NewGuid().ToString('N')); $null=[IO.Directory]::CreateDirectory($tmp)
  try{
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if([IO.Path]::GetExtension($f) -eq '.zip'){ try{ $z=[IO.Compression.ZipFile]::OpenRead($f) }catch{ throw 'This zip is damaged or not a real zip. Download it again.' }; try{ $e=@($z.Entries | Where-Object { $_.Name -eq 'car.dat' }); if($e.Count -ne 1){ throw 'There is no car for this app in this zip, or more than one.' }; [IO.Compression.ZipFileExtensions]::ExtractToFile($e[0],(Join-Path $tmp 'car.dat'))
        foreach($n in 'preview.jpg','README.txt'){ $x=$z.Entries | Where-Object { $_.FullName -eq ($e[0].FullName -replace '(files[\\/])?car\.dat$','')+$n } | Select-Object -First 1; if($x){ [IO.Compression.ZipFileExtensions]::ExtractToFile($x,(Join-Path $tmp $n)) } } } finally { $z.Dispose() } }
    else{ $x=@($f,(Join-Path $f 'files')) | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'car.dat') } | Select-Object -First 1; if(!$x){ throw 'There is no car in this folder.' }; [IO.File]::Copy((Join-Path $x 'car.dat'),(Join-Path $tmp 'car.dat')); foreach($n in 'preview.jpg','README.txt'){ if(Test-Path -LiteralPath (Join-Path $f $n)){ [IO.File]::Copy((Join-Path $f $n),(Join-Path $tmp $n)) } } }
    $r=Join-Path $tmp 'README.txt'; if(Test-Path -LiteralPath $r){ $t=[IO.File]::ReadAllText($r); $i=$t.IndexOf("`nCREDITS"); if($i -ge 0){ [IO.File]::WriteAllText((Join-Path $tmp 'info.txt'),$t.Substring($i+1).Trim()) }; [IO.File]::Delete($r) }
    $c=ReadCar (Join-Path $tmp 'car.dat'); if($script:AllCars | Where-Object { $_.Id -eq $c.Id }){return $c.Id}; $c.Folder=$tmp
    $dst=Join-Path $here ('replacers/'+$c.Id)
    $null=[IO.Directory]::CreateDirectory((Split-Path $dst))
    [IO.Directory]::Move($tmp,$dst)
    $c.Id } finally { if(Test-Path -LiteralPath $tmp){[IO.Directory]::Delete($tmp,$true)} } }

if(Test-Path -LiteralPath $note){ $g=[IO.File]::ReadAllText($note).Trim(); if($g -and (IsGame $g)){ $script:Game=$g } }

function Get-ReplacementGame { $script:Game }
function Select-ReplacementGame($path){
 $prior=$script:Game
 try{SetGame $path;Refresh $null}catch{$script:Game=$prior;throw}
}
function Read-Replacements {
 Refresh $null
 $script:List
}
function Import-Replacement($zip){
 Refresh $null
 $id=AddCar $zip
 Refresh $null
 $script:AllCars|Where-Object Id -eq $id|Select-Object -First 1
}
function Set-Replacement($id,$on){
 Refresh $null
 $target=$script:List|Where-Object Id -eq $id
 if(!$target){throw 'Car has changed. Refresh first.'}
 $ids=@($script:List|Where-Object {$_.Id -ne $id -and $_.State -in 'on','part'}|ForEach-Object Id)
 if($on){$ids+=$id}
 Change $ids
}
function Update-Replacement($spawn){Refresh $null;Change (NewIds @($spawn))}
function Restore-Replacements {Refresh $null;Restore}
function Test-Recovery {Halfway}
function Import-OriginalBackup($id,$path){
 Refresh $null
 $car=$script:List|Where-Object Id -eq $id
 if(!$car){throw 'Unknown car'}
 if([IO.File]::Exists($path)){OldBackup $car '' $path}else{OldBackup $car $path}
}
function Find-Game($path){ FindGame $path }
function Get-GameFiles{ for($i=0;$i -lt 3;$i++){ [pscustomobject]@{Name=$names[$i];Size=$sizes[$i]} } }
function Get-ReplacementNotes { @($script:Skipped) }
function Get-ReplacementHint { $h=$script:Hint; $script:Hint=''; $h }
function Set-RunNames([string[]]$names){ $script:RunNames=@($names) }
# The folders of a car that is off, all versions of it, so the app can take it out of the list. The backup of the original car stays.
function Get-ReplacementFolders($id){
 Refresh $null
 $car=$script:List|Where-Object Id -eq $id
 if(!$car){throw 'This car is not in the list any more.'}
 $all=@($script:AllCars|Where-Object {$_.Name -eq $car.Name -and $_.Spawn -eq $car.Spawn})
 if(@($all|Where-Object {$_.State -ne 'off'})){throw 'Turn this car off first. Then you can remove it.'}
 foreach($c in $all){
  $dirs=@(Join-Path $here "replacers\$($c.Id)")
  if($script:Game){$dirs+=Join-Path $script:Game "Hazey Car Loader data\cars\$($c.Id)"}
  foreach($d in $dirs){if(Test-Path -LiteralPath $d){NoLink $d;$d}}
 }
}
function Remove-OldReplacement($path){Refresh $null;Uninstall (OldCar $path)}
Export-ModuleMember -Function Get-LastFileProblem,Get-ReplacementGame,Select-ReplacementGame,Read-Replacements,Import-Replacement,Set-Replacement,Update-Replacement,Restore-Replacements,Test-Recovery,Import-OriginalBackup,Remove-OldReplacement,Get-ReplacementNotes,Get-ReplacementHint,Get-ReplacementFolders,Set-RunNames,Get-GameFiles,Find-Game

