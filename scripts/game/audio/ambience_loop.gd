class_name AmbienceLoop
extends MusicTrack
## One ambience loop of the dungeon (DECISIONS JU16 as amended, ARCHITECTURE §39.8 "As built", UI_DESIGN 32.9): a
## MusicTrack the Audio service plays on its Ambience channel ([code]data/audio/ambience/<id>.tres[/code], Audio
## .play_ambience) rather than its music, about 18 dB under the effects. Its own class keeps the two tables apart (a
## content folder holds one type). Shared, cached instances: never change one at runtime.
