# Kanata IPA Layer, `pps.xkb` & `si-sayura` Cheat-Sheet

NixOS (GNOME + IBus `m17n`) reference for Pāli, Prakrit, Sanskrit, and Sinhala (`pps` XKB layout, Kanata `ipa` and `navigation` layers, and `m17n` `si-sayura` phonetic Sinhala input).

## 1. Layer Triggers & Home-Row Mods (Kanata)

| Action | Keys | Behavior |
| :--- | :--- | :--- |
| Enter `ipa` layer | Hold `caps` + tap `g`, release both | Switches active base layer via `(layer-switch ipa)`; stays active until exited. Keep GNOME input on `pps`. |
| Exit `ipa` layer | Tap physical `esc` or `caps` | Runs `@base` (`(layer-switch base)`) and returns to normal typing. |
| Vim navigation | Hold `caps` + `h` / `j` / `k` / `l` | Momentary `navigation` layer: `left` / `down` / `up` / `rght`. Tap `caps` alone sends `esc`; tap `esc` toggles `caps-word`. |
| Bilateral home-row mods | Left: `a s d f` / Right: `j k l ;` | Left: `lalt rmet lsft lctl`. Right: `rctl rsft rmet ralt` (150 ms tap / 200 ms hold). Both `s` and `l` send `rmet` (`ISO_Level3_Shift`). |

## 2. Kanata `ipa` Layer Map

```text
Row 1: [esc: @base] [q: ʔ] [w: ɖ] [e: ə] [r: ɛ] [t: ʈ] [y: ɲ] [u: u] [i: i] [o: ɔ] [p: p]
Row 2: [caps: @base] [a: æ] [s: ʃ] [d: d] [f: ɡ] [g: ŋ] [h: h] [j: j] [k: k] [l: ɭ] [;: ː]
Row 3: [z: ʒ] [x: ˈ] [c: ◌͡◌] [v: ʋ] [b: ⁿ] [n: ɳ] [m: ᵐ] [,: ,] [.: .] [/: /]
```

Plain ASCII `d` stays open on the home row (while retroflex `ɖ` sits on `w`). Common multi-key sequences:

- `t` + `c` + `s` → `t͡ʃ`
- `d` + `c` + `z` → `d͡ʒ`
- `b` + `d` → `ⁿd`
- `b` + `f` → `ⁿɡ`
- `m` + `b` → `ᵐb`

### Kanata `ipa` Symbols

| Key | Output | Codepoint | Sound / Use |
| :--- | :--- | :--- | :--- |
| `q` | `ʔ` | `U+0294` | Glottal stop |
| `w` | `ɖ` | `U+0256` | Voiced retroflex stop |
| `e` | `ə` | `U+0259` | Schwa (unstressed Sinhala) |
| `r` | `ɛ` | `U+025B` | Open-mid front vowel |
| `t` | `ʈ` | `U+0288` | Voiceless retroflex stop |
| `y` | `ɲ` | `U+0272` | Palatal nasal |
| `o` | `ɔ` | `U+0254` | Open-mid back vowel |
| `a` | `æ` | `U+00E6` | Near-open front (`ඇ`) |
| `s` | `ʃ` | `U+0283` | Voiceless postalveolar fricative |
| `f` | `ɡ` | `U+0261` | IPA script g (voiced velar stop) |
| `g` | `ŋ` | `U+014B` | Velar nasal |
| `l` | `ɭ` | `U+026D` | Retroflex lateral |
| `;` | `ː` | `U+02D0` | IPA length mark |
| `z` | `ʒ` | `U+0292` | Voiced postalveolar fricative (`d͡ʒ`) |
| `x` | `ˈ` | `U+02C8` | Primary stress mark |
| `c` | `◌͡◌` | `U+0361` | Combining tie bar (type between two letters) |
| `v` | `ʋ` | `U+028B` | Labiodental approximant (`ව`) |
| `b` | `ⁿ` | `U+207F` | Prenasalised stop prefix (`ⁿd`, `ⁿɡ`) |
| `n` | `ɳ` | `U+0273` | Retroflex nasal |
| `m` | `ᵐ` | `U+1D50` | Prenasalised stop prefix (`ᵐb`) |

## 3. `pps.xkb` Level 3 / Level 4 Definitions

Trigger Level 3 with `<RWIN>` (`ISO_Level3_Shift`, `Mod5`), mapped bilaterally to holding `s` (left hand) or `l` (right hand). Add `Shift` for Level 4 uppercase. `<LWIN>` stays `Super_L` (`Mod4`) and `<RALT>` stays `Alt_R` (`Mod1`).

| Slot / Key | Level 3 / Level 4 | Unicode | Notes |
| :--- | :--- | :--- | :--- |
| `<AD01>` `q` | `æ` / `Æ` | `U00E6` / `U00C6` | Short `ඇ` |
| `<AD02>` `w` | `ǣ` / `Ǣ` | `U01E3` / `U01E2` | Long `ඈ` |
| `<AD03>` `e` | `ē` / `Ē` | `U0113` / `U0112` | Long `ඒ` |
| `<AD05>` `t` | `ṭ` / `Ṭ` | `U1E6D` / `U1E6C` | Retroflex t |
| `<AD07>` `u` | `ū` / `Ū` | `U016B` / `U016A` | Long u |
| `<AD08>` `i` | `ī` / `Ī` | `U012B` / `U012A` | Long i |
| `<AD09>` `o` | `ō` / `Ō` | `U014D` / `U014C` | Long `ඕ` |
| `<AC01>` `a` | `ā` / `Ā` | `U0101` / `U0100` | Long a |
| `<AC02>` `s` | `ṣ` / `Ṣ` | `U1E63` / `U1E62` | Retroflex `ෂ` |
| `<AC03>` `d` | `ḍ` / `Ḍ` | `U1E0D` / `U1E0C` | Retroflex d |
| `<AC05>` `g` | `ṅ` / `Ṅ` | `U1E45` / `U1E44` | Velar nasal |
| `<AC06>` `h` | `ḥ` / `Ḥ` | `U1E25` / `U1E24` | Visarga (`ඃ`) |
| `<AC09>` `l` | `ḷ` / `Ḷ` | `U1E37` / `U1E36` | Retroflex l |
| `<AB01>` `z` | `ś` / `Ś` | `U015B` / `U015A` | Palatal `ශ` |
| `<AB04>` `v` | `ñ` / `Ñ` | `U00F1` / `U00D1` | Palatal nasal |
| `<AB05>` `b` | `◌̆` | `U0306` | Combining breve (`n̆g`, `n̆d`, `m̆b`) |
| `<AB06>` `n` | `ṇ` / `Ṇ` | `U1E47` / `U1E46` | Retroflex nasal |
| `<AB07>` `m` | `ṃ` / `Ṃ` | `U1E43` / `U1E42` | Niggahīta / anusvāra |
| `<AB08>` `,` | `ṁ` / `Ṁ` | `U1E41` / `U1E40` | Anusvāra dot-above |
| `<AB09>` `.` | `ŋ` / `Ŋ` | `U014B` / `U014A` | Eng / velar nasal |

## 4. Sinhala `si-sayura` Quick Reference (IBus `m17n`)

Switch GNOME input source to `si-sayura` for Sinhala script (switch back to `pps` before using Kanata's `ipa` layer).

| Category | Key rule / pattern | Examples |
| :--- | :--- | :--- |
| Vowels (short / long) | Double the vowel key for long forms; `q` or `A` for `ඇ`, doubled (`qq` / `AA`) for `ඈ` | `a/aa` (`අ`/`ආ`), `q/qq` or `A/AA` (`ඇ`/`ඈ`), `i/ii` (`ඉ`/`ඊ`), `u/uu` (`උ`/`ඌ`), `e/ee` (`එ`/`ඒ`), `o/oo` (`ඔ`/`ඕ`) |
| Special signs | `x` for anusvāra (`ං`); `Q` or `hH` for visarga (`ඃ`) | `si x` → `සිං`, `du Q` / `du hH` → `දුඃ` |
| Aspirated (*mahāprāṇa*) | Append uppercase `H` after the base consonant | `kH` (`ඛ`), `gH` (`ඝ`), `cH` (`ඡ`), `tH` (`ථ`), `dH` (`ධ`), `pH` (`ඵ`), `bH` (`භ`) |
| Prenasalised (*sanyaka*) | Append uppercase `G` after the voiced stop | `gG` (`ඟ`), `jG` (`ඦ`), `DG` (`ඬ`), `dG` (`ඳ`), `bG` (`ඹ`) |
| `w` / `W` & medials | `w` / `W` for `ව` / `ව්`; `R` (*rakārāṁśaya*) and `Y` (*yansaya*) after a consonant | `w` (`ව`), `kR` (`ක්‍ර`), `kY` (`ක්‍ය`) |

## 5. Sample Anki Entries (`Sinhala-Pali Lexicon`)

| Language | `Script` (`si-sayura`) | `Romanisation` (`pps.xkb`) | `IPA` (Kanata `ipa`) | `Gloss` |
| :--- | :--- | :--- | :--- | :--- |
| Sinhala | ලොකු හාමුදුරුවෝ | loku hāmuduruwō | `/loku haːmuduruʋoː/` | senior monk (respectful) |
| Sinhala | කරනවා | karanavā | `/kəˈrənəʋaː/` | to do (shows `ə` reduction) |
| Sinhala | හඳ | han̆da | `/həⁿdə/` | moon (`b+d` → `ⁿd`) |
| Pāli | — | paṭiccasamuppāda | `/pəʈit͡ʃt͡ʃəsəˈmuppaːdə/` | dependent origination |
