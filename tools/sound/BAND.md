# The band: what the instrument makers say about their instruments

All: `inst(m, d, v, g, k="")`. `from instruments.strings import *`, `from instruments.winds import *`, `from instruments.struck import *`.

## Strings (strings.py)

- `ukulele` 60-84 strums and light tunes. `banjo` 48-81 rolls and comic answers, tiring as a carpet. `nylon` 40-79 arpeggios, quiet tunes. `steel` 40-81 full strums.
- `baritone` 35-76 surf riffs, tremolo picking written as sixteenths; amp and spring built in, little room. `upright` 28-60 carries the low end. `ebass` 28-64 fight drive, `!` is a pick.
- `fiddle` 55-93 (best 62-88), `cello` 36-72: bowed, vibrato only on notes over 0.3 s. `section` 36-91 eight players, stereo. `trem` 48-91 bow tremolo. `pizz` 36-88 eight pluckers, 4 dB quieter on purpose.
- Marks plucked: `.` palm-stopped, `?` dead chuck, `!` dug in, `~` soft and ringing. Bowed: `.` spiccato, `?` airy, `!` bite, `~` slide in.
- `strums(player, notes, strum=.018, grid=.5, up=None)` plays `line` chords as real strums: use it for guitar and ukulele instead of `Player.play`.
- `legato(player, notes)` ties `~` notes into one bow stroke or hammer-on: write every singing line with it. The player's inst must be the function itself, not a lambda.
- `chord(inst, ms, d, v, g, strum, up, k)`, `rasg(ms, d, v, g, strokes=4, gap=.052)` return sound: `player.put(x, song.at(beat))`; the rasg lands `(strokes-1)*gap` seconds after its start.
- Weak: solo fiddle notes over 2 s in the open; low cello attacks scratch; `section` 3 to 4 notes at a time, low in the mix, with hall; `trem` below C4 is noise. The first use of a pitch costs time (section 0.3 s).

## Winds and voices (winds.py)

- `clarinet` 50-91 hollow below 66, singing from 69, squeaky klezmer above 82. `bassclarinet` 34-67 tiptoe with `.`. `flute` 60-96. `whistle` (tin) 74-98: `!` cut, `!~` roll. `whistling` 72-98 a person whistling.
- `trumpet` 54-86 open. `mutetrumpet` 54-86 "wa", `!` "WAH", `~` wa-wa on longer notes, `.` `?` closed. `trombone` 40-72 smears with `~`. `tuba` 28-60 the oom. `jug` 31-55. `melodica` 53-89, `harmonica` 55-91 (`~` bends), `kazoo` 50-79 sparingly, `hum` 43-72.
- Stereo: `horns` 43-79 three players in unison, chords with `+`. `accordion` 41-93 chords, `.` for the pah. `organ` 36-91, `!` or v above .75 pulls more stops. `pedal` 24-50 menace. `choir` (ah) 43-81, `choir_oh` 43-79, notes of 1 s or more, `?` hums, `.` "bap". `groan` 34-60 five zombie beans, 1.5 s or more. `hey` 55-74 a loose shout.
- Marks: `~` slides in from below, `~!` big scoop, `~.` falls off the end, `.` short, `!` accent, `?` ghost.
- True slurs, **a different thing from the strings' `legato`** (same name, so import it under another name: `from instruments.winds import legato as slur`): `song.player("cl", slur(clarinet))`, then `~` joins a note to the next. One per player, melodies only.
- Winds take 15 to 45 ms to speak, choir and pedal about 100: `late=-.02`, choir `-.05`.
- Weak: `hey`, dry solo `choir`, exposed `kazoo`; `flute` and `organ` attacks are plain, give them a room; `groan` turns to mush in fast lines.

## Percussion, mallets, piano (struck.py)

- Drums aim at real kit balance at v=.7. `kick` (`.` dry, `!` wooden beater, `~` open), `snare` (`?` ghost, `!` rimshot, `.` rim click, `~` press roll), `brush` (`!` slap, `~` stirs for d) and `swish(d, v, g)`, `tom` m 53/48/43, `hat` (`?` tight, `!` loose, `~` open for d, `.` foot), `ride` (`!` bell, `~` wash, `.` choked), `crash` (`.` choked, `~` swell over d), `splash`.
- Hands and feet: `tambourine` (`~` shaken), `shaker` (late=-.02), `claps` (`.` one person, `!` seven, `~` applause), `snaps`, `stomp` (`!` everybody, `.` one foot).
- Junk: `washboard`, `cajon` (`!` slap), `sleigh`, `castanets`, `guiro`; m is the size for `woodblock` 72-96, `cowbell` 60-76, `tin` 60-84, `anvil` 76-92.
- Big: `framedrum`, `taiko` m 28-45 (`.` rim, `~` growing roll), `timpani` 38-60 (`~` roll, `~!` crescendo).
- Pitched: `marimba` 36-96, `xylophone` 65-108, `glock` 77-108, `celesta` 60-103, `musicbox` 60-100, `kalimba` 48-88, `vibes` 53-89, `bells` 60-79 (a bar each), `pots` 57-88, `piano` and `honky` 24-103. `~` rolls marimba, xylophone and pots, and is the pedal on piano.
- `kit(m, ...)` plays the whole kit by General MIDI number. Grooves return `{instrument: notes}`: `two_beat`, `train`, `stomp_clap`, `shuffle`, `waltz`, `junk`; `tom_fill` returns a list; `play(song, parts, stem="beat")` makes the players. Starting points, not finished parts.
- Weak: marimba, celesta, vibes are nearly pure tones when soft (room, v above .4). Kick and taiko live below 100 Hz: give them a partner that small speakers can play. Ride wash fills gaps.
- `cents` reads piano, low glock, bells, pots and timpani wrongly; they are in tune.

## For all composers

Pickups in the game ring in A minor / C major pentatonic at any moment. Stay in keys where that never hurts: C major, A minor, E phrygian, D dorian, G mixolydian, F lydian, with short trips elsewhere.
