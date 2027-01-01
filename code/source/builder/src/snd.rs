//! Sound of a car inside the game's own audio. A car's package (.hzsound) holds only what it adds: new sound records for
//! the game's two lists and its recordings as a change to one of the game's sound banks. Made by maker/geluidpak.cjs.
use crate::{fnv, r32, r64};
use anyhow::{bail, ensure, Context, Result};

pub const LISTS: u64 = 0x2248_09cf_b044_4ed7; // nested archive of audio.rpf with the two lists
pub const NAMES: u64 = 0x1f59_393d_72ae_05bb;
pub const SOUNDS: u64 = 0xeea9_04ba_cae4_1bbe;
/// A bank of 1.06 MB plays, one of 1.28 MB gave a silent engine.
const BANK_MAX: usize = 1_064_960;

struct Rd<'a> { d: &'a [u8], at: usize }
impl<'a> Rd<'a> {
    fn take(&mut self, n: usize) -> Result<&'a [u8]> {
        let b = self.at.checked_add(n).and_then(|e| self.d.get(self.at..e)).context("the sound package is cut short")?;
        self.at += n;
        Ok(b)
    }
    fn n(&mut self) -> Result<usize> { Ok(r32(self.take(4)?, 0)? as usize) }
    fn rows(&mut self, w: usize) -> Result<Vec<&'a [u8]>> {
        let n = self.n()?;
        Ok(self.take(n.checked_mul(w).context("size")?)?.chunks_exact(w).collect())
    }
    fn end(&self) -> Result<()> { ensure!(self.at == self.d.len(), "the sound package has the wrong length"); Ok(()) }
}

pub struct Package<'a> { pub names: &'a [u8], pub sounds: &'a [u8], pub bank: &'a [u8], volume: Vec<&'a [u8]> }

pub fn open(d: &[u8]) -> Result<Package<'_>> {
    ensure!(d.starts_with(b"HZSOUND1"), "not a sound package this loader knows");
    let mut r = Rd { d, at: 8 };
    let mut part = || { let n = r.n()?; r.take(n) };
    let (names, sounds, bank, v) = (part()?, part()?, part()?, part()?);
    let mut w = Rd { d: v, at: 0 };
    let p = Package { names, sounds, bank, volume: w.rows(4)? };
    w.end()?;
    r.end()?;
    Ok(p)
}

impl Package<'_> {
    /// the sound records with the car's volume `db` (the player's choice in the app; 0 = as the maker made it)
    pub fn louder(&self, db: f32) -> Result<Vec<u8>> {
        let mut s = self.sounds.to_vec();
        let size = r32(&s, 16)? as usize;
        for p in &self.volume {
            let o = r32(p, 0)? as usize;
            ensure!(o >= 4 && o + 2 <= size && s.get(20 + o - 4..20 + o) == Some(&[6, 3, 0, 4][..]), "the sound package has a wrong volume place");
            let v = i16::from_le_bytes([s[20 + o], s[21 + o]]) as f32 + db * 100.0;
            // the game's own sounds go up to +26 dB
            s[20 + o..22 + o].copy_from_slice(&(v.round().clamp(-10000.0, 2600.0) as i16).to_le_bytes());
        }
        Ok(s)
    }
}

/// the tables behind the records: record ids, (names), places of names / banks / sounds, references, places of references
struct Tables { limit: usize, mid: usize, wide: bool, at: Vec<(usize, usize, usize)> }
fn tables(b: &[u8]) -> Result<Tables> {
    let limit = 8 + r32(b, 4)? as usize;
    let mut a = limit;
    for _ in 0..2 { a += 4 + r32(b, a)? as usize; }
    let (mid, wide) = (a, [581, 61].contains(&r32(b, 0)?));
    let mut at = Vec::new();
    for w in [8usize, 12, 4, 4, 4, 8, 4] {
        if w == 12 && !wide { at.push((0, 12, 0)); continue }
        let n = r32(b, a)? as usize;
        at.push((a + 4, w, n));
        a += 4 + n * w;
    }
    ensure!(a == b.len(), "the game's sound list has an unknown form");
    Ok(Tables { limit, mid, wide, at })
}

/// adds a car's records to `now` (the game's list `stock`, or that list with other cars already in it)
pub fn add(stock: &[u8], now: &[u8], part: &[u8]) -> Result<Vec<u8>> {
    let mut r = Rd { d: part, at: 0 };
    let (len, sum) = (r.n()?, r64(r.take(8)?, 0)?);
    ensure!(len == stock.len() && sum == fnv(stock), "the sound was made for another game version");
    let (base_refs, size) = (r.n()?, r.n()?);
    let mut blob = r.take(size)?.to_vec();
    let (ids, names) = (r.rows(8)?, r.rows(12)?);
    let places = [r.rows(4)?, r.rows(4)?, r.rows(4)?];
    let (refs, uses) = (r.rows(8)?, r.rows(4)?);
    r.end()?;
    let t = tables(now)?;
    ensure!(base_refs == tables(stock)?.at[5].2, "the sound was made for another game version");
    let in_blob = |p: &[u8], n: usize| -> Result<usize> { let o = r32(p, 0)? as usize; ensure!(o + n <= size, "the sound package points outside itself"); Ok(o) };
    // references: those to the game's own keep their number, the car's own come behind the other cars'
    let (have, shift) = (t.at[5].2, t.at[5].2 - base_refs);
    for p in &uses {
        let o = in_blob(p, 4)?;
        let n = r32(&blob, o)? as usize;
        ensure!(n < base_refs + refs.len(), "the sound package has a wrong reference");
        if n >= base_refs { blob[o..o + 4].copy_from_slice(&((n + shift) as u32).to_le_bytes()); }
    }
    let row = |k: usize| now[t.at[k].0..t.at[k].0 + t.at[k].1 * t.at[k].2].chunks_exact(t.at[k].1);
    // the two index tables are sorted by their last byte, then by value
    let index = |k: usize, more: &[&[u8]]| -> Result<Vec<u8>> {
        let w = t.at[k].1 - 4;
        let key = |x: &[u8]| { let mut v = [0u8; 8]; v[..w].copy_from_slice(&x[..w]); let v = u64::from_le_bytes(v); (v & 255, v) };
        let mut l: Vec<Vec<u8>> = row(k).map(|x| x.to_vec()).collect();
        ensure!(l.windows(2).all(|p| key(&p[0]) < key(&p[1])), "the game's sound list is not in the known order");
        for x in more {
            let o = in_blob(&x[w..], 1)?;
            let mut v = x.to_vec();
            v[w..].copy_from_slice(&((t.limit - 8 + o) as u32).to_le_bytes());
            l.push(v);
        }
        l.sort_by_key(|x| key(x));
        ensure!(l.windows(2).all(|p| key(&p[0]) != key(&p[1])), "another car that is on uses the same sound names");
        let mut o = (l.len() as u32).to_le_bytes().to_vec();
        for x in l { o.extend(x); }
        Ok(o)
    };
    let mut out = now[..4].to_vec();
    out.extend(((t.limit - 8 + size) as u32).to_le_bytes());
    out.extend(&now[8..t.limit]);
    out.extend(&blob);
    out.extend(&now[t.limit..t.mid]);
    out.extend(index(0, &ids)?);
    ensure!(t.wide || names.is_empty(), "the sound package has names where the game has none");
    if t.wide { out.extend(index(1, &names)?); }
    let mut table = |k: usize, more: Vec<[u8; 4]>, raw: &[&[u8]]| {
        let (a, w, n) = t.at[k];
        out.extend(((n + more.len() + raw.len()) as u32).to_le_bytes());
        out.extend(&now[a..a + w * n]);
        for x in more { out.extend(x); }
        for x in raw { out.extend(*x); }
    };
    let moved = |l: &[&[u8]]| -> Result<Vec<[u8; 4]>> { l.iter().map(|p| Ok(((t.limit + in_blob(p, 4)?) as u32).to_le_bytes())).collect() };
    for (i, l) in places.iter().enumerate() { table(2 + i, moved(l)?, &[]); }
    table(5, vec![], &refs);
    table(6, moved(&uses)?, &[]);
    let z = tables(&out)?;
    ensure!(z.at[5].2 == have + refs.len() && z.at[0].2 == t.at[0].2 + ids.len(), "the sound list came out wrong");
    Ok(out)
}

/// the sound bank `stock` with the car's recordings
pub fn bank(stock: &[u8], part: &[u8]) -> Result<Vec<u8>> {
    let mut r = Rd { d: part, at: 0 };
    let (len, sum) = (r.n()?, r64(r.take(8)?, 0)?);
    ensure!(len == stock.len() && sum == fnv(stock), "the recordings were made for another game version");
    let (size, n) = (r.n()?, r.n()?);
    ensure!(size <= BANK_MAX.max(stock.len()), "the recordings are too big for the game ({size} bytes)");
    let mut out = Vec::with_capacity(size);
    for _ in 0..n {
        match (r.n()?, r.n()?) {
            (0, l) => out.extend(r.take(l)?),
            (1, l) => { let o = r.n()?; out.extend(o.checked_add(l).and_then(|e| stock.get(o..e)).context("the recordings are damaged")?); }
            _ => bail!("the recordings are damaged"),
        }
        ensure!(out.len() <= size, "the recordings are damaged");
    }
    r.end()?;
    ensure!(out.len() == size, "the recordings are damaged");
    Ok(out)
}
