# Sound inside the game's own audio (no VISE): the car has a small package (.hzsound) and hazeybuild.exe joins it with the
# sound lists of your game, in memory only. Here: on or off, and the volume.

# Puts in $c what the car has. A car with this sound does not also get the VISE sound, or you would hear two engines.
function ReadNative($c,$j) {
    if(!$j.native_sound.path){ return }
    $c.Native=$true
    $c.AudioWanted=$false
    $c.NativeOn=!(Exists (Join-Path $c.Dir 'native-sound-off'))
    $c.AudioNote='The sound is part of the game, also after tuning. Uncheck to use the sound of the donor car.'
    $f=Join-Path $c.Dir 'native-sound-volume.txt'
    $db=0.0
    if((Exists $f) -and [double]::TryParse([IO.File]::ReadAllText($f).Trim(),'Float',[cultureinfo]::InvariantCulture,[ref]$db)) {
        $c.Volume=[int][Math]::Max(20,[Math]::Min(200,10*[Math]::Round(10*[Math]::Pow(10,$db/20))))
    }
}

function SetNative($c,[bool]$on) {
    MustBeClosed
    $f=Join-Path $c.Dir 'native-sound-off'
    if($on){ if(Exists $f){ [IO.File]::Delete($f) } } else{ [IO.File]::WriteAllText($f,'off') }
}

# The volume in %: 100 is how the maker made it, 200 is 6 dB louder, 50 is 6 dB softer.
function SetVolume($c,[int]$percent) {
    MustBeClosed
    if(!$c.Native){ throw 'This car has no sound of its own in the game.' }
    $f=Join-Path $c.Dir 'native-sound-volume.txt'
    $percent=[Math]::Max(20,[Math]::Min(200,$percent))
    if($percent -eq 100){ if(Exists $f){ [IO.File]::Delete($f) }; return }
    [IO.File]::WriteAllText($f,(20*[Math]::Log10($percent/100)).ToString('0.00',[cultureinfo]::InvariantCulture))
}

# A new version of a car keeps what you chose.
function KeepNative($from,$to) {
    foreach($n in 'native-sound-off','native-sound-volume.txt') {
        $p=Join-Path $from $n
        if((Exists $p) -and !(Exists (Join-Path $to $n))){ [IO.File]::Copy($p,(Join-Path $to $n)) }
    }
}
