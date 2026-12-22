# The bezel film

A 60 second, 1080p30 film of the trackpad app bezel, rendered in Blender's Cycles from a laptop modelled in code, with a song and sound effects synthesised in code.
Nothing here uses Apple's logo, lettering, footage or 3D files, and nothing was made by an image, video or music generator.

## Make it again

```sh
sudo apt-get install ffmpeg espeak-ng fluidsynth sonic-pi-samples musescore-general-soundfont fonts-noto-core fonts-jetbrains-mono fonts-inter libegl1
python3.13 -m venv venv && venv/bin/pip install -r requirements.txt
./make.sh            # about two hours on 4 CPU cores; stop and rerun it freely, finished parts are kept
```

The renders are kept in `keys`, next to this folder. With them in place, a change to the screens, words, lighting balance, colour or song only needs the last two steps of
`make.sh` (about 40 minutes). A change to the laptop, the cameras or the studio needs the keys rendered again: delete the ones for that shot.

## How it fits together

| File | What it is |
|---|---|
| `timeline.py` | Tempo, scenes and every gesture curve. Picture and sound both read it, so a tick is heard on the frame where the level moves |
| `laptop_spec.py` | The laptop's measurements in centimetres |
| `textures.py`, `model.py` | Key legends and speaker holes; the laptop, the studio and one light group per light |
| `camera.py`, `shots.py` | The camera rig and every move in the film |
| `renderkeys.py`, `oidn.py` | Renders the laptop at about 450 moments, one picture per light, and cleans the noise |
| `screens.py`, `pad.py`, `endcard.py`, `draw.py` | What the display and the trackpad show, drawn live for every frame, and the closing card |
| `core.py`, `comp.py` | Finds each surface point in the two nearest renders, plays the lights, adds the live graphics, lens blur, motion blur and grain |
| `film.py` | Composes all 1800 frames and joins them with the song |
| `score.py` | The song: 100 BPM, A flat major, one four-note motif, a note for each edge |
| `effects.py` | The haptic ticks and clicks, the lid, the fingers on the glass, the swipe, Mission Control and the camera's air |
| `sound.py` | Mixes and masters song and effects. The song dips for a few hundredths of a second under every tick |
| `sheet.py`, `look.py`, `crop.py`, `hear.py`, `ticks.py` | For checking: contact sheets, stills, close crops, a picture of the mix, and whether every tick is heard over the song |

Scenes sit on whole bars of 2.4 seconds. To retime one, edit `SCENES` and the gesture times under it in `timeline.py`, then its shot in `shots.py`.

## Credits

Drum one-shots: the CC0 samples that ship with Sonic Pi. Piano and strings: MuseScore General soundfont (MIT). Voice: eSpeak NG through a vocoder in `score.py`.
Effects: made in `effects.py`, with two impacts from the same CC0 set under the big hits. No recordings of Apple's sounds.
Type: Inter, Noto Serif, JetBrains Mono (SIL Open Font License). Code on screen: `StepMapper.swift` from this app.
