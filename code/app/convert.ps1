# Replacement cars of other makers that come with their own installer. This app never runs that installer: it only reads the data
# (place in the game file, the original bytes or their SHA-256, the new bytes) and makes its own car of it, with backup and off switch.
# Two forms are known: byte ranges in one .dat file, and pairs of files named after their place (123456.antes and 123456.new).

function ReadAll($e) {
    $in=$e.Open()
    try {
        $m=New-Object IO.MemoryStream
        $in.CopyTo($m)
        ,$m.ToArray()
    } finally{ $in.Dispose() }
}

# The pieces of a .dat with byte ranges, or nothing if it is something else. Every piece is checked against its own SHA-256.
function RangeParts([byte[]]$b) {
    $size=(Get-GameFiles)[0].Size
    foreach($at in 12,0) {
        $n=if($at){ if($b.Length -lt 100){ return }; [BitConverter]::ToInt32($b,8) } else{ [int]::MaxValue }
        if($n -lt 1){ continue }
        $p=$at
        $list=@()
        $ok=$true
        while($list.Count -lt $n -and $p -lt $b.Length) {
            if($p+76 -gt $b.Length){ $ok=$false; break }
            $o=[BitConverter]::ToInt64($b,$p)
            $z=[BitConverter]::ToInt32($b,$p+8)
            if($o -lt 0 -or $z -lt 1 -or $z -gt 8000000 -or $o+$z -gt $size -or $p+76+$z -gt $b.Length){ $ok=$false; break }
            $new=New-Object 'byte[]' $z
            [Array]::Copy($b,$p+76,$new,0,$z)
            $want=[BitConverter]::ToString($b,$p+44,32).Replace('-','')
            if((HashBytes $new) -ne $want){ $ok=$false; break }
            $old=New-Object 'byte[]' 32
            [Array]::Copy($b,$p+12,$old,0,32)
            $list+=[pscustomobject]@{File='levels.rpf';At=$o;Old=$old;New=$new}
            $p+=76+$z
        }
        if($ok -and $list -and ($list.Count -eq $n -or ($at -eq 0 -and $p -eq $b.Length))) {
            $tail=if($p -lt $b.Length){ [Text.Encoding]::UTF8.GetString($b,$p,[Math]::Min(2000,$b.Length-$p)) } else{ '' }
            return [pscustomobject]@{Parts=$list;Text=$tail}
        }
    }
}

# Is there such a car in this zip? Gives back what it is made of, without reading the big files yet.
function ForeignReplacer($entries) {
    $before=@($entries | Where-Object { $_.Name -match '^\d+\.(antes|before|orig|original|stock|vanilla)$' })
    if($before){ return 'pairs' }
    foreach($e in @($entries | Where-Object { $_.Name -match '\.dat$' -and $_.Name -ne 'car.dat' -and $_.Length -gt 100 })) {
        $in=$e.Open()
        $r=New-Object IO.BinaryReader($in)
        try{ $h=$r.ReadBytes(88) } finally{ $r.Dispose() }
        if($h.Length -lt 88){ continue }
        $n=[BitConverter]::ToInt32($h,8)
        $name=[Text.Encoding]::ASCII.GetString($h,0,8)
        $size=(Get-GameFiles)[0].Size
        foreach($at in 12,0) {
            $o=[BitConverter]::ToInt64($h,$at)
            $z=[BitConverter]::ToInt32($h,$at+8)
            if($o -ge 0 -and $z -gt 0 -and $z -le 8000000 -and $o+$z -le $size -and ($at -eq 0 -or ($n -gt 0 -and $n -le 20000 -and $name -match '^[A-Za-z0-9_]{8}$'))){ return 'ranges' }
        }
    }
}

# Makes a zip with car.dat of it, in the form this app knows.
function ConvertReplacer($path,$title,$to) {
    $files=@(Get-GameFiles)
    $zip=[IO.Compression.ZipFile]::OpenRead($path)
    try {
        $entries=@($zip.Entries | Where-Object Name)
        # the scripts are only read as text: which game file, and which car is replaced
        $text=''
        foreach($e in $entries | Where-Object { $_.Name -match '\.(txt|md|ps1|py|cmd|bat|json|cs)$' -and $_.Length -lt 400KB } | Select-Object -First 30){ $text+=[Text.Encoding]::UTF8.GetString((ReadAll $e))+"`n" }
        $parts=@()
        foreach($b in @($entries | Where-Object { $_.Name -match '^\d+\.(antes|before|orig|original|stock|vanilla)$' })) {
            $stem=[IO.Path]::GetFileNameWithoutExtension($b.Name)
            $dir=$b.FullName.Substring(0,$b.FullName.Length-$b.Name.Length)
            $n=@($entries | Where-Object { $_ -ne $b -and $_.FullName.StartsWith($dir+$stem+'.') -and $_.Length -eq $b.Length })
            if($n.Count -ne 1){ throw "The new data that belongs to $($b.Name) was not found in this mod." }
            $hits=@('levels.rpf','packs.rpf','audio.rpf' | Sort-Object { -[regex]::Matches($text,[regex]::Escape($_),'IgnoreCase').Count })
            if($text -notmatch [regex]::Escape($hits[0])){ throw 'This mod does not say which game file it changes.' }
            $old=ReadAll $b
            $parts+=[pscustomobject]@{File=$hits[0];At=[long]$stem;Old=[byte[]]((HashBytes $old) -split '(..)' -ne '' | ForEach-Object { [Convert]::ToByte($_,16) });New=(ReadAll $n[0])}
        }
        if(!$parts) {
            foreach($e in @($entries | Where-Object { $_.Name -match '\.dat$' -and $_.Name -ne 'car.dat' -and $_.Length -lt 1GB })) {
                $r=RangeParts (ReadAll $e)
                if($r) {
                    if($text -match 'audio\.rpf' -and $text -notmatch 'levels\.rpf'){ throw 'This mod changes the sound file of the game (audio.rpf). This app does not change that file.' }
                    $parts+=$r.Parts
                    $text=$r.Text+"`n"+$text
                }
            }
        }
        if(!$parts){ throw 'The car data in this mod is damaged or not known.' }
        $use=@($parts | ForEach-Object File | Select-Object -Unique)
        foreach($f in $use){ if($f -notin $files.Name){ throw "This mod changes $f. This app does not change that file." } }
        $spawn=''
        foreach($q in '\(replaces ([a-z0-9_]{2,24})\)','spawn name:? *`?"?([a-z0-9_]{2,24})','in place of the [^(\r\n]{1,60}\(([a-z0-9_]{2,24})\)','replaces:? (?:the )?[^(\r\n]{0,60}\(([a-z0-9_]{2,24})\)'){ if(!$spawn -and $text -match "(?i)$q"){ $spawn=$matches[1].ToLowerInvariant() } }
        if(!$spawn){ $spawn='unknown' }
        # the same data under another file name is the same car
        $mark=@($parts | ForEach-Object { "$($_.File)|$($_.At)|$(HashBytes $_.New)" } | Sort-Object) -join ';'
        foreach($c in Read-Replacements) {
            if(@($c.Parts).Count -eq $parts.Count -and (@($c.Parts | ForEach-Object { "$($files[$_.F].Name)|$($_.At)|$($_.New.Replace('-','').ToLowerInvariant())" } | Sort-Object) -join ';') -eq $mark){ return $c }
        }
        $m=New-Object IO.MemoryStream
        $w=New-Object IO.BinaryWriter($m)
        $put={ param($s) $q=[Text.Encoding]::UTF8.GetBytes($s); $w.Write([int]$q.Length); $w.Write([byte[]]$q) }
        $w.Write([Text.Encoding]::ASCII.GetBytes('AUTOPAK1'))
        & $put ($title.Replace('_',' '))
        & $put $(if($spawn -eq 'unknown'){ 'a car of the game' } else{ "the $spawn" })
        & $put $spawn
        $w.Write([int]$use.Count)
        foreach($f in $use){ & $put $f; $w.Write([long]($files | Where-Object Name -eq $f).Size) }
        $w.Write([int]$parts.Count)
        foreach($p in $parts) {
            $w.Write([int][Array]::IndexOf([string[]]$use,[string]$p.File))
            $w.Write([long]$p.At)
            $w.Write([int]$p.New.Length)
            $w.Write([byte[]]$p.Old)
            $sha=[Security.Cryptography.SHA256]::Create()
            $w.Write([byte[]]$sha.ComputeHash([byte[]]$p.New))
            $w.Write([byte[]]$p.New)
        }
        $w.Flush()
        $all=$m.ToArray()
        $out=[IO.Compression.ZipFile]::Open($to,'Create')
        try {
            $s=$out.CreateEntry('files/car.dat','NoCompression').Open()
            $s.Write($all,0,$all.Length)
            $sum=[Security.Cryptography.SHA256]::Create().ComputeHash($all)
            $s.Write($sum,0,32)
            $s.Dispose()
            $photo=$entries | Where-Object { $_.Name -match '\.(jpg|jpeg|png)$' -and $_.Length -lt 20MB } | Sort-Object { -$_.Length } | Select-Object -First 1
            if($photo){ $s=$out.CreateEntry('preview.jpg','NoCompression').Open(); $q=ReadAll $photo; $s.Write($q,0,$q.Length); $s.Dispose() }
            $info="CREDITS`r`nThis car was made by someone else. Hazey Car Loader read its data; its installer was not run.`r`n"
            foreach($e in $entries | Where-Object { $_.Name -match '^(read ?me|lisez-?moi|leia-?me|l[ei]esmij|credits|cr.ditos)[^/]*\.(txt|md)$' -and $_.Length -lt 200KB } | Select-Object -First 3){ $info+="`r`n--- $($e.Name)`r`n"+[Text.Encoding]::UTF8.GetString((ReadAll $e)).Trim()+"`r`n" }
            $s=$out.CreateEntry('README.txt').Open(); $q=[Text.Encoding]::UTF8.GetBytes("$title`r`n$info"); $s.Write($q,0,$q.Length); $s.Dispose()
        } finally{ $out.Dispose() }
    } finally{ $zip.Dispose() }
}
