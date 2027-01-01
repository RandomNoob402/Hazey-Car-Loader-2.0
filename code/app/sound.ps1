# Sound packs contain data only. No script or program is imported from a car.
$script:Loops=@('idle','low','mid','high')
$script:Shifts=@('dsg1','dsg2','down1','down2')
function CheckWave([byte[]]$b,$name){
    $limit=if($name -in $script:Shifts){19200}else{1920000}
    $u={param($i) [BitConverter]::ToUInt32($b,$i)}
    if($b.Length -lt 46 -or $b.Length -gt ($limit+44) -or $b.Length%2 -or
       (&$u 0) -ne 0x46464952 -or (&$u 4) -ne ($b.Length-8) -or (&$u 8) -ne 0x45564157 -or
       (&$u 12) -ne 0x20746d66 -or (&$u 16) -ne 16 -or (&$u 20) -ne 65537 -or
       (&$u 24) -ne 48000 -or (&$u 28) -ne 96000 -or (&$u 32) -ne 1048578 -or
       (&$u 36) -ne 0x61746164 -or (&$u 40) -ne ($b.Length-44)){
        throw "Invalid $name.wav. Use mono PCM, 48 kHz, 16 bit, standard WAV header."
    }
}
# Makes the sound files of other makers fit: any normal WAV becomes mono, 48 kHz, 16 bit. Effects that are too long are faded out.
function ToWave([byte[]]$b,$name){
    try{CheckWave $b $name;return ,$b}catch{$why=$_.Exception.Message}
    $bad="$name.wav is not a normal WAV file. Use PCM WAV, not MP3 or OGG."
    if($b.Length -lt 46 -or [BitConverter]::ToUInt32($b,0) -ne 0x46464952 -or [BitConverter]::ToUInt32($b,8) -ne 0x45564157){throw $bad}
    $fmt=-1;$at=-1;$size=0;$i=12
    while($i+8 -le $b.Length){
        $id=[BitConverter]::ToUInt32($b,$i);[long]$z=[BitConverter]::ToUInt32($b,$i+4)
        if($id -eq 0x20746d66){$fmt=$i+8}
        if($id -eq 0x61746164){$at=$i+8;$size=[int][Math]::Min($z,$b.Length-$at);break}
        $next=[long]$i+8+$z+($z%2)
        if($next -gt $b.Length){break}
        $i=[int]$next
    }
    if($fmt -lt 0 -or $at -lt 0){throw $bad}
    $kind=[BitConverter]::ToUInt16($b,$fmt);$ch=[BitConverter]::ToUInt16($b,$fmt+2);$rate=[BitConverter]::ToUInt32($b,$fmt+4);$bits=[BitConverter]::ToUInt16($b,$fmt+14)
    if($kind -eq 65534){$kind=[BitConverter]::ToUInt16($b,$fmt+24)}
    if($kind -notin 1,3 -or $ch -lt 1 -or $ch -gt 8 -or $rate -lt 8000 -or $rate -gt 192000 -or ($kind -eq 3 -and $bits -ne 32) -or ($kind -eq 1 -and $bits -notin 8,16,24,32)){throw $bad}
    $step=[int]($bits/8);$row=$step*$ch;$n=[int][Math]::Floor($size/$row)
    if($n -lt 2){throw "$name.wav is empty."}
    $most=if($name -in $script:Shifts){9600}elseif($name -in $script:Loops){960000}else{192000}
    $want=[int][Math]::Floor([double]$n*48000/$rate)
    if($want -gt $most){
        if($name -in $script:Loops){throw "$name.wav is longer than 20 seconds."}
        $want=$most;$fade=480
        $n=[Math]::Min($n,[int][Math]::Ceiling([double]$most*$rate/48000)+2)
    }else{$fade=0}
    $v=New-Object 'double[]' $n
    for($k=0;$k -lt $n;$k++){
        $sum=0.0;$p=$at+$k*$row
        for($c=0;$c -lt $ch;$c++){
            if($bits -eq 16){$sum+=[BitConverter]::ToInt16($b,$p)}
            elseif($bits -eq 24){$sum+=($b[$p]+256*$b[$p+1]+65536*$b[$p+2]-$(if($b[$p+2] -ge 128){16777216}else{0}))/256.0}
            elseif($bits -eq 8){$sum+=($b[$p]-128)*256.0}
            elseif($kind -eq 3){$sum+=[BitConverter]::ToSingle($b,$p)*32767.0}
            else{$sum+=[BitConverter]::ToInt32($b,$p)/65536.0}
            $p+=$step
        }
        $v[$k]=$sum/$ch
    }
    $o=New-Object 'byte[]' (44+2*$want)
    $w={param($q,$x) [BitConverter]::GetBytes([uint32]$x).CopyTo($o,$q)}
    &$w 0 0x46464952;&$w 4 ($o.Length-8);&$w 8 0x45564157;&$w 12 0x20746d66;&$w 16 16;&$w 20 65537;&$w 24 48000;&$w 28 96000;&$w 32 1048578;&$w 36 0x61746164;&$w 40 (2*$want)
    $ratio=[double]$rate/48000;$last=$n-1
    for($k=0;$k -lt $want;$k++){
        $x=$k*$ratio;$a=[int][Math]::Floor($x)
        $y=if($a -ge $last){$v[$last]}else{$v[$a]+($v[$a+1]-$v[$a])*($x-$a)}
        if($fade -and $k -ge $want-$fade){$y*=($want-$k)/$fade}
        if($y -gt 32767){$y=32767}elseif($y -lt -32768){$y=-32768}elseif($y -ne $y){$y=0}
        $q=[int]$y -band 65535
        $o[44+2*$k]=$q -band 255;$o[45+2*$k]=$q -shr 8
    }
    CheckWave $o $name
    ,$o
}
function SavePack($items,$prefix,$dest,$reader,$model){
    $rows=@($items|Where-Object {$_.Path.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -and $_.Path -match '/idle\.wav$'})
    if(!$rows.Count){return}
    if($rows.Count -ne 1 -or $model -notmatch '^[a-f0-9]{16}$'){throw 'Sound needs a single WAV set and a 16-digit model hash.'}
    $dir=$rows[0].Path -replace 'idle\.wav$',''
    $folder=Join-Path $dest 'hazey-sound'
    $null=[IO.Directory]::CreateDirectory($folder)
    $count=0
    $extras=@('pop1','pop2','pop3','turbo','start')
    foreach($n in ($script:Loops+$script:Shifts+$extras)){
        $row=@($items|Where-Object {$_.Path -eq "$dir$n.wav"})
        if(!$row.Count -and $n -notin $script:Loops){continue}
        if($row.Count -ne 1 -or $row[0].Size -gt 24MB){throw "Missing, duplicate or oversized $n.wav"}
        $data=& $reader $row[0]
        $data=ToWave $data $n
        [IO.File]::WriteAllBytes((Join-Path $folder "$n.wav"),$data)
        if($n -notin $extras){$count++}
    }
    CompleteShifts $folder
    $meta=@($items|Where-Object {$_.Path -eq ($dir+'sound.json') -or $_.Path -eq ($prefix+'sound.json')})
    if($meta.Count){
        if($meta.Count -ne 1 -or $meta[0].Size -gt 8192){throw 'Invalid sound.json'}
        [IO.File]::WriteAllBytes((Join-Path $folder 'sound.json'),(& $reader $meta[0]))
    }
    $rpm='850,2100,3500,5300,5550'
    $cfg=@($items|Where-Object {$_.Path -eq ($dir+'rpm.txt')})
    if($cfg.Count){
        if($cfg.Count -ne 1 -or $cfg[0].Size -gt 80){throw 'Invalid rpm.txt'}
        $rpm=[Text.Encoding]::ASCII.GetString((& $reader $cfg[0])).Trim()
    }
    $opt=SoundOptions $folder
    if($opt.rpm){$rpm=$opt.rpm -join ','}
    TestRPM $rpm
    [IO.File]::WriteAllText((Join-Path $folder 'rpm.txt'),$rpm)
}
function TestRPM($rpm){
    if($rpm -notmatch '^[1-9][0-9]{2,4}(,[1-9][0-9]{2,4}){4}$'){throw 'Expected five RPM values in rpm.txt'}
    $last=0
    foreach($v in $rpm.Split(',')){if([int]$v -le $last -or [int]$v -gt 25000){throw 'RPM must increase up to 25000.'};$last=[int]$v}
}
function PackInfo($c){
    $d=Join-Path $c.Dir 'hazey-sound'
    if(!$c.Model -or $c.Broken -or !(Exists (Join-Path $d 'rpm.txt'))){return}
    $rpm=[IO.File]::ReadAllText((Join-Path $d 'rpm.txt'))
    TestRPM $rpm
    $waves=@{}
    foreach($n in ($script:Loops+$script:Shifts)){
        $f=Join-Path $d "$n.wav"
        if($n -in $script:Shifts -and !(Exists $f)){continue}
        if(([IO.FileInfo]$f).Length -gt 1920044){throw 'WAV too large'}
        $b=[IO.File]::ReadAllBytes($f)
        CheckWave $b $n
        $waves[$n]=$b
    }
    if($waves.Count -notin 4,8){throw 'Incomplete shift sounds'}
    $opt=SoundOptions $d
    $fx=@{}
    foreach($n in 'pop1','pop2','pop3','turbo','start'){
        $file=Join-Path $d "$n.wav"
        if(Exists $file){
            if(([IO.FileInfo]$file).Length -gt 384044){throw 'Effect longer than four seconds'}
            $bytes=[IO.File]::ReadAllBytes($file)
            CheckWave $bytes $n
            $fx[$n]=$bytes
        }
    }
    @{FX=$fx;Options=$opt;Waves=$waves;RPM=$rpm.Split(',');Key=$c.Model.Substring(2).ToUpperInvariant()}
}
# The folder in the launcher folder where VISE is: next to vodka.exe or larp.exe, or in bin-test or bin. $null = no VISE.
function ViseRoot {
    if(!$script:Base){return $null}
    foreach($r in 'bin-test','','bin'){
        if(Exists (Join-Path (Join-Path $script:Base $r) 'vise_core.dll')){return $r}
    }
    return $null
}
$script:ViseSeen=@{}
function ViseProblem {
    $r=ViseRoot
    if($null -eq $r){return 'Custom sound needs VISE. Install VISE in your launcher first (free, on GitHub).'}
    $v=(Join-Path $script:Base $r).TrimEnd('\')
    try{
        $lib="$v\scripts\lib\audio.luau";$asi="$v\plugins\vise-luau.asi"
        if(!(Exists $asi)){return 'VISE has no script loader (plugins\vise-luau.asi). Install VISE again.'}
        if(!(Exists $lib)){return 'VISE has no audio library (scripts\lib\audio.luau). Update VISE.'}
        # Not tied to one version of VISE: what counts is that it can play engine sounds.
        $key="$asi|$(([IO.FileInfo]$asi).Length)|$([IO.File]::GetLastWriteTimeUtc($asi).Ticks)"
        if(!$script:ViseSeen.ContainsKey($key)){
            $script:ViseSeen[$key]=[Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($asi)).Contains('engine_bind')
        }
        $t=[IO.File]::ReadAllText($lib)
        if(!$script:ViseSeen[$key] -or $t -notmatch 'function Audio\.register_model_engine' -or $t -notmatch 'function Audio\.tick_player_engine'){return 'This VISE is too old for custom sound. Update VISE.'}
    }catch{return 'Cannot read VISE files.'}
    return ''
}
function SoundState {
    Join-Path $script:Mods 'hazeyloader\audio-state.json'
}
function SoundIndex {
    $p=SoundState
    if(Exists $p){
        $i=[IO.File]::ReadAllText($p)|ConvertFrom-Json
        # up to 0.7.1 the files were always in bin-test
        if($null -eq $i.root){$i|Add-Member -Force NoteProperty root 'bin-test'}
        return $i
    }
    [pscustomobject]@{ids=@();files=@();root=''}
}
function SafeSoundPath($rel,$root){
    if($root -notin '','bin-test','bin'){throw 'Invalid sound folder'}
    if($rel -notmatch '^(plugins/HazeyGear\.asi|scripts/HazeyAudio\.luau|scripts/hazey_audio/[0-9A-F]{16}/(idle|low|mid|high|dsg[12]|down[12]|pop[123]|turbo|start)\.wav)$'){throw 'Invalid sound path'}
    $p=$script:Base
    foreach($part in ($(if($root){"$root/"})+$rel).Split('/')){
        $p=Join-Path $p $part
        if((Exists $p) -and ((Get-Item -Force -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Linked path skipped: $part"}
    }
    $p
}
function WriteSound($path,[byte[]]$data){
    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
    $stream=[IO.File]::Open($path,'CreateNew','Write','None')
    try{$stream.Write($data,0,$data.Length)}catch{$stream.Dispose();[IO.File]::Delete($path);throw}finally{$stream.Dispose()}
}
function SetAudio($id,[bool]$enable){
    MustBeClosed
    $old=SoundIndex
    $root=ViseRoot
    if($null -eq $root){$root=$old.root}
    $ids=@($old.ids|Where-Object {$_ -and $_ -ne $id})
    if($enable){
        $problem=ViseProblem
        if($problem){throw $problem}
        $ids+=$id
    }elseif($id -notin $old.ids){return}
    $out=@{}
    $fxLines=@()
    $lua="local Audio = require('audio')`nif not vise.audio or not vise.audio.engine_bind then return end`n"
    foreach($key in $ids){
        $c=AudioCar $key
        $a=PackInfo $c
        if(!$c.On -or !$a){throw "No active car with a valid sound pack: $key"}
        $hash=$a.Key
        if($hash -eq '333933EF5F5740D8' -and ((Exists (Join-Path $script:Base "$root\scripts\S65W222_V12.luau")) -or (Exists (Join-Path $script:Base "$root\plugins\S65W222Gear.asi")))){throw 'Manual S65 audio already installed. Move the standalone S65 script and ASI aside first to avoid double sound.'}
        $prefix="hazey_audio/$hash"
        if($out.ContainsKey("scripts/$prefix/idle.wav")){throw "Two sound packs target the same car: $hash"}
        $volume=([double]$a.Options.volume).ToString('0.00',[cultureinfo]::InvariantCulture)
        if($a.FX.Count){
            $values=@()
            foreach($n in ($a.FX.Keys|Sort-Object)){
                $out["scripts/$prefix/$n.wav"]=$a.FX[$n]
                $values+="$n='$prefix/$n.wav'"
            }
            $fxLines+="effects['0x$hash']={"+($values -join ',')+"}"
        }
        foreach($n in $a.Waves.Keys){$out.Add("scripts/$prefix/$n.wav",$a.Waves[$n])}
        if($a.Waves.Count -eq 8){$out['plugins/HazeyGear.asi']=OwnFile 'HazeyGear.asi'}
        $lua+="Audio.register_model_engine('0x$hash', { loops = {`n"
        for($i=0;$i -lt 4;$i++){
            $lua+="{path='$prefix/$($script:Loops[$i]).wav',rpm=$($a.RPM[$i])},`n"
        }
        $lua+="},ref_rpm=$($a.RPM[4]),volume=$volume,near=2.0,far=55.0})`n"
    }
    if($fxLines.Count){
        $lua+="local effects={}`n"+($fxLines -join "`n")+"`n"+[io.file]::ReadAllText((Join-Path $here 'effects.luau'))+"`n"
    }
    if($ids.Count){$out['scripts/HazeyAudio.luau']=[Text.Encoding]::ASCII.GetBytes($lua+"vise.on_tick(function() Audio.tick_player_engine() end)`n")}
    $before=@{};$after=@{};$records=@()
    foreach($row in $old.files){
        $p=SafeSoundPath $row.path $old.root
        if(Exists $p){
            $b=[IO.File]::ReadAllBytes($p)
            if((HashBytes $b) -ne $row.sha){throw "Existing audio file changed outside the loader. Back it up and move it aside first: $p"}
            $before[$p]=$b
        }
    }
    foreach($rel in $out.Keys){
        $p=SafeSoundPath $rel $root
        if((Exists $p) -and !$before.ContainsKey($p)){throw "Audio file already exists. Move it aside first: $p"}
        $after[$p]=$out[$rel]
        $records+=@{path=$rel;sha=(HashBytes $out[$rel])}
    }
    $state=SoundState
    if(Exists $state){$before[$state]=[IO.File]::ReadAllBytes($state)}
    if($ids.Count){$after[$state]=[Text.Encoding]::UTF8.GetBytes((@{root=$root;ids=$ids;files=$records}|ConvertTo-Json -Depth 5))}
    $written=@();$removed=@()
    try{
        foreach($p in $before.Keys){
            if($after.ContainsKey($p) -and (HashBytes $before[$p]) -eq (HashBytes $after[$p])){$after.Remove($p);continue}
            [IO.File]::Delete($p);$removed+=$p
        }
        foreach($p in $after.Keys){WriteSound $p $after[$p];$written+=$p}
    }catch{
        foreach($p in $written){[IO.File]::Delete($p)}
        foreach($p in $removed){WriteSound $p $before[$p]}
        throw
    }
}
function ChooseAudio($id,[bool]$enable){
    $c=GetCar $id
    MustBeClosed
    if($c.Native){SetNative $c $enable;Refresh;return}
    if(!$c.HasAudio){throw 'This car has no complete audio pack.'}
    if(!$enable -or ($c.On -and !(ViseProblem))){SetAudio $id $enable}
    $off=Join-Path $c.Dir 'hazey-sound/off'
    if($enable){if(Exists $off){[IO.File]::Delete($off)}}
    elseif($c.HasAudio){[IO.File]::WriteAllText($off,'off')}
    Refresh
}
function EnablePack($id){
    $c=GetCar $id
    if($c.HasAudio -and !$c.Native -and !(Exists (Join-Path $c.Dir 'hazey-sound/off')) -and !(ViseProblem)){
        SetAudio $id $true
    }
}
