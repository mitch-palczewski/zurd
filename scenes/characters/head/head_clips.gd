class_name HeadClips
extends RefCounted

## Single source of truth for head.glb clip names. These must match the Blender action names
## and the AnimationTree states/clips exactly — rename a clip here and in the tree together.
## Callers use HeadClips.HAPPY etc. rather than bare strings so a rename touches one file.

const IDLE := &"idle"
const TALK_LOOP := &"talk_loop"
const BLINK := &"blink"

# Expression state-machine poses.
const HAPPY := &"happy"
const ANGRY := &"angry"
const SAD := &"sad"
const SURPRISED := &"surprised"

# react_* one-shots (laugh, shock, ...) get added here as they are authored.
