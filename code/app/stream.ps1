# Cars that other makers made for VISE: loose model files for mods\stream, or a VISE package. Programs in such a zip are never installed.
$script:StreamTypes='zft|zdr|ztd|zcd|zdd|zbn|zmap|ztyp|zmt|zfd|mrf|zmmd|awc|dat151|needs'

function ViseDir {
    $r=ViseRoot
    if($null -eq $r){ return $null }
    (Join-Path $script:Base $r).TrimEnd('\')
}

# Why cars for VISE cannot work in this launcher. Empty = they can.
function StreamProblem([bool]$package=$false) {
    $v=ViseDir
    if(!$v){ return 'This car needs VISE. Install VISE in your launcher first (free, on GitHub).' }
    $f="$v\plugins\vise-vfs.asi"
    if(!(Exists $f)){ return 'This car needs plugins\vise-vfs.asi, a part of VISE. Install VISE again.' }
    if($package) {
        $key="pack|$f|$((Get-Item -LiteralPath $f).LastWriteTimeUtc.Ticks)"
        if(!$script:ViseSeen.ContainsKey($key)) {
            $script:ViseSeen[$key]=[Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($f)).Contains('ranges.json')
        }
        if(!$script:ViseSeen[$key]){ return 'This car is a VISE package. Your VISE is too old for that. Update VISE.' }
    }
    ''
}

# The data files of a VISE car in a zip: where they are and where they go.
function StreamRows($entries) {
    $rows=@()
    foreach($e in $entries) {
        $p=$e.FullName.Replace('\','/')
        if(!$e.Name){ continue }
        if($p -match '(?:^|/)packages/([^/]+)/(.+)$') {
            $pack=$matches[1]
            $rest=$matches[2]
            if($rest -match '^(plugins|scripts)/' -or $rest -notmatch "\.($($script:StreamTypes)|json|bin|dgtex|meta|xml|ymt|txt|jpg|png)$"){ continue }
            $rows+=[pscustomobject]@{Entry=$e;Kind='package';Pack=$pack;To=$rest}
        } elseif($p -match "(?:^|/)stream/(.+\.($($script:StreamTypes)))$") {
            $rows+=[pscustomobject]@{Entry=$e;Kind='stream';Pack='';To=$matches[1]}
        }
    }
    if(!$rows) {
        # model files without a stream folder around them
        foreach($e in $entries) {
            if($e.Name -match "\.($($script:StreamTypes))$") {
                $p=$e.FullName.Replace('\','/')
                $to=if($p -match '(?:^|/)(addon/.+)$'){ $matches[1] } else{ $e.Name }
                $rows+=[pscustomobject]@{Entry=$e;Kind='stream';Pack='';To=$to}
            }
        }
    }
    foreach($r in $rows) {
        if($r.To -match '(^|/)\.\.?(/|$)' -or "$($r.Pack)/$($r.To)" -match '[:*?"<>|\x00-\x1f]' -or $r.Pack -match '^\.' -or $r.To.Length -gt 180) {
            throw "This car has a file name that is not allowed: $($r.To)"
        }
    }
    $rows
}

# The cars in a list of model files: bison1800.zft, bison1800_hi.zft -> bison1800. Loose parts of a car are not counted.
function StreamCars($names) {
    $all=@($names | Where-Object { $_ -match '\.zft$' } | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_).ToLowerInvariant() } | Select-Object -Unique)
    $s=@($all | Where-Object { "${_}_hi" -in $all -or "${_}_mid" -in $all } | Sort-Object Length)
    if(!$s){ $s=@($all | ForEach-Object { $_ -replace '_(hi|mid)$','' } | Select-Object -Unique | Sort-Object Length) }
    $keep=@()
    foreach($x in $s){ if(!($keep | Where-Object { $x.StartsWith("${_}_") })){ $keep+=$x } }
    $keep
}

function StreamLibrary{ Join-Path $script:Mods 'hazeyloader\vise-cars' }

function NoLinkedPath($p) {
    # a link to another place is never followed
    while($p -and $p.Length -gt $script:Base.Length) {
        if((Exists $p) -and ((Get-Item -Force -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint)){ throw "This is a link to another place, so it is not touched: $p" }
        $p=Split-Path $p -Parent
    }
}

# Where the parts of a car are when it is off and when it is on.
function StreamParts($id) {
    $lib=Join-Path (StreamLibrary) $id
    $v=ViseDir
    $j=[IO.File]::ReadAllText("$lib\car.json") | ConvertFrom-Json
    foreach($x in @($j.parts)) {
        if("$x" -eq 'stream'){ [pscustomobject]@{Off="$lib\stream";On=$(if($v){"$v\mods\stream\$id"})} }
        elseif("$x" -match '^package:([^\\/:]+)$' -and $matches[1] -notmatch '^\.'){ [pscustomobject]@{Off="$lib\packages\$($matches[1])";On=$(if($v){"$v\packages\$($matches[1])"})} }
        else{ throw 'The description of this car is damaged. Add its zip again.' }
    }
}

function Read-StreamCars {
    if(!$script:Mods -or !(Exists (StreamLibrary))){ return }
    foreach($d in Get-ChildItem -LiteralPath (StreamLibrary) -Directory | Where-Object { $_.Name -notlike '.*' -and (Exists (Join-Path $_.FullName 'car.json')) }) {
        $c=[pscustomobject]@{Id=$d.Name;Name=$d.Name;Version='';Cars=@();Programs=@();On=$false;Package=$false;AddOn=$false;Broken='';Folder=$d.FullName;Picture=$null;Info=$null}
        try {
            $j=[IO.File]::ReadAllText((Join-Path $d.FullName 'car.json')) | ConvertFrom-Json
            $c.Name="$($j.name)"
            $c.Version="$($j.version)"
            $c.Cars=@($j.cars)
            $c.Programs=@($j.programs)
            $c.AddOn=[bool]$j.addon
            $c.Package=[bool]@(@($j.parts) | Where-Object { $_ -like 'package:*' })
            $parts=@(StreamParts $d.Name)
            $on=@($parts | Where-Object { $_.On -and (Exists $_.On) }).Count
            $c.On=$on -gt 0
            if($on -and $on -ne $parts.Count){ $c.Broken='Only a part of this car is on. Turn it off and on again.' }
            elseif(!$on -and @($parts | Where-Object { !(Exists $_.Off) })){ $c.Broken='Files of this car are missing. Add its zip again.' }
        } catch{ $c.Broken=$_.Exception.Message }
        foreach($n in 'preview.jpg','preview.png'){ $f=Join-Path $d.FullName $n; if(!$c.Picture -and (Exists $f)){ $c.Picture=$f } }
        $f=Join-Path $d.FullName 'info.txt'
        if(Exists $f){ $c.Info=$f }
        $c
    }
}

# Every loose model that VISE lays over the game: name -> files. Also mods that were put there by hand.
function Get-Overlays {
    $o=@{}
    if(!$script:Base){ return $o }
    $v=ViseDir
    $dirs=@()
    if($v) {
        $dirs+="$v\mods\stream"
        if(Exists "$v\packages"){ $dirs+=Get-ChildItem -LiteralPath "$v\packages" -Directory -ErrorAction SilentlyContinue | ForEach-Object { "$($_.FullName)\stream" } }
    }
    foreach($d in $dirs | Select-Object -Unique) {
        if(!(Exists $d)){ continue }
        foreach($f in Get-ChildItem -LiteralPath $d -Recurse -File -ErrorAction SilentlyContinue) {
            $k=$f.Name.ToLowerInvariant()
            if(!$o[$k]){ $o[$k]=@() }
            $o[$k]+=$f.FullName
        }
    }
    $o
}

# The files of other mods that cover this car of the game, for example vstr_hi.zft over the Albany V-STR.
function OverlayOf($over,$spawn) {
    foreach($x in '_hi','_mid',''){ foreach($f in @($over["$spawn$x.zft".ToLowerInvariant()])){ if($f){ $f } } }
}

# The folder of a mod inside mods\stream, to name it in a message.
function OverlayName($file) {
    $v=ViseDir
    $r=if($v -and $file.StartsWith($v,[StringComparison]::OrdinalIgnoreCase)){ $file.Substring($v.Length+1) } else{ $file }
    $r
}

function CopyEntry($e,$to) {
    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
    $in=$e.Open()
    try {
        $out=[IO.File]::Open($to,'CreateNew','Write','None')
        try{ $in.CopyTo($out,1048576) } finally{ $out.Dispose() }
    } finally{ $in.Dispose() }
}

function Import-StreamZip($path,$title) {
    MustBeClosed
    $zip=[IO.Compression.ZipFile]::OpenRead($path)
    $new=$null
    try {
        $entries=@($zip.Entries)
        $rows=@(StreamRows $entries)
        if(!$rows){ throw 'There are no car files in this zip.' }
        if(($rows | ForEach-Object { $_.Entry.Length } | Measure-Object -Sum).Sum -gt 2GB){ throw 'This mod is larger than 2 GB.' }
        $twice=@($rows | Group-Object { "$($_.Kind)|$($_.Pack)|$($_.To)" } | Where-Object Count -gt 1)
        if($twice){ throw "This zip holds more than one version of the same file ($($twice[0].Group[0].To)). Unpack it and drop only the folder of the version you want." }
        $cars=@(StreamCars ($rows | ForEach-Object { $_.Entry.Name }))
        $packs=@($rows | Where-Object Kind -eq 'package' | ForEach-Object Pack | Select-Object -Unique)
        $id=if($cars){ $cars[0] } elseif($packs){ $packs[0] } else{ $title }
        $id=($id -replace '[^\w\-]','_').ToLowerInvariant()
        if($id.Length -gt 60){ $id=$id.Substring(0,60) }
        if(!$id){ throw 'This car has no usable name.' }
        $lib=Join-Path (StreamLibrary) $id
        $new=Join-Path (StreamLibrary) ('.new-'+[guid]::NewGuid().ToString('N'))
        NoLinkedPath (StreamLibrary)
        $null=[IO.Directory]::CreateDirectory($new)
        foreach($r in $rows) {
            $to=if($r.Kind -eq 'package'){ "$new\packages\$($r.Pack)\$($r.To.Replace('/','\'))" } else{ "$new\stream\$($r.To.Replace('/','\'))" }
            CopyEntry $r.Entry $to
        }
        $readme=$entries | Where-Object { $_.Name -match '^(read ?me|lisez-?moi|leia-?me|l[ei]esmij|credits|cr.ditos)[^/]*\.(txt|md)$' -and $_.Length -lt 200KB } | Sort-Object { $_.FullName.Length }
        $text=''
        foreach($e in $readme | Select-Object -First 3) {
            $s=New-Object IO.StreamReader($e.Open())
            try{ $text+="--- $($e.Name)`r`n$($s.ReadToEnd().Trim())`r`n`r`n" } finally{ $s.Dispose() }
        }
        if($text){ [IO.File]::WriteAllText("$new\info.txt",$text) }
        $photo=$entries | Where-Object { $_.Name -match '\.(jpg|jpeg|png)$' -and $_.Length -lt 20MB } | Sort-Object { if($_.Name -match 'preview|screenshot|apercu'){0}else{1} },{ -$_.Length } | Select-Object -First 1
        if($photo){ CopyEntry $photo "$new\preview$(if($photo.Name -match '\.png$'){'.png'}else{'.jpg'})" }
        $version=if("$text $title" -match '(?i)(?:version|versi.n|vers.o|\bv)[ .:_]*(\d+(?:[.\-]\d+)+)'){ $matches[1].Replace('-','.') } else{ '' }
        $j=@{
            schema=1
            name="$title".Replace('_',' ')
            version=$version
            cars=$cars
            addon=[bool]@($rows | Where-Object { $_.Kind -eq 'stream' -and $_.To -match '(^|/)addon/' })
            parts=@(@(if($rows | Where-Object Kind -eq 'stream'){ 'stream' })+@($packs | ForEach-Object { "package:$_" }))
            programs=@($entries | Where-Object { $_.Name -match '\.(asi|dll|exe|luau|lua|cmd|bat|ps1)$' } | ForEach-Object { $_.FullName.Replace('\','/') } | Select-Object -Unique)
        }
        [IO.File]::WriteAllText("$new\car.json",($j | ConvertTo-Json -Depth 4))
        $was=Exists $lib
        $on=$false
        if($was){ $on=[bool](Read-StreamCars | Where-Object { $_.Id -eq $id -and $_.On }); if($on){ Set-StreamCar $id $false }; Bin $lib }
        [IO.Directory]::Move($new,$lib)
        $new=$null
        $wait=''
        if($on){ try{ Set-StreamCar $id $true } catch{ $wait=Friendly $_ } }
        [pscustomobject]@{Id=$id;Name=$title;Updated=$was;Kind='Stream';Programs=$j.programs;Wait=$wait}
    } finally {
        $zip.Dispose()
        if($new -and (Exists $new)){ [IO.Directory]::Delete($new,$true) }
    }
}

# On = the files are in mods\stream (or packages). Off = they are in the app's own folder. Nothing is copied or deleted.
function Set-StreamCar($id,[bool]$on) {
    MustBeClosed
    if($id -notmatch '^[\w\-]{1,60}$'){ throw 'Unknown car.' }
    $c=Read-StreamCars | Where-Object Id -eq $id
    if(!$c){ throw 'This car is not here any more.' }
    $parts=@(StreamParts $id)
    if($on) {
        $p=StreamProblem $c.Package
        if($p){ throw $p }
        foreach($x in $parts){ if(!(Exists $x.Off) -and !(Exists $x.On)){ throw 'Files of this car are missing. Add its zip again.' } }
        $over=Get-Overlays
        foreach($x in $parts | Where-Object { Exists $_.Off }) {
            foreach($f in Get-ChildItem -LiteralPath $x.Off -Recurse -File) {
                # the game cannot read longer paths, VISE skips those files
                if([Text.Encoding]::UTF8.GetByteCount($x.On+$f.FullName.Substring($x.Off.Length)) -gt 250){ throw 'The path to your launcher folder is too long for this car. Move the launcher to a shorter folder, for example C:\Games.' }
            }
            foreach($f in Get-ChildItem -LiteralPath $x.Off -Recurse -File | Where-Object { $_.Name -match "\.($($script:StreamTypes))$" }) {
                $hit=@($over[$f.Name.ToLowerInvariant()])[0]
                if($hit){ throw "Another mod already has $($f.Name). Turn that one off or remove it first: $(OverlayName $hit)" }
            }
        }
        if(Get-ReplacementGame) {
            $same=@(Read-Replacements | Where-Object { $_.State -in 'on','part' -and $_.Spawn -in $c.Cars })
            if($same){ throw "$($same[0].Name) replaces the same car of the game. Turn it off first under Replacers." }
        }
    }
    $done=@()
    try {
        foreach($x in $parts) {
            $from=if($on){ $x.Off } else{ $x.On }
            $to=if($on){ $x.On } else{ $x.Off }
            if(!$from -or !(Exists $from)){ continue }
            NoLinkedPath $from
            NoLinkedPath $to
            if(Exists $to){ throw "There is already a folder here: $to" }
            $null=[IO.Directory]::CreateDirectory((Split-Path $to -Parent))
            [IO.Directory]::Move($from,$to)
            $done+=,@($from,$to)
        }
    } catch {
        foreach($m in $done){ [IO.Directory]::Move($m[1],$m[0]) }
        throw
    }
}

function Remove-StreamCar($id) {
    Set-StreamCar $id $false
    Bin (Join-Path (StreamLibrary) $id)
}
