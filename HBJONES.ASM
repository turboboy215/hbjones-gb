;**********************************************************************************************
;*                               The ROM header                                               *
;**********************************************************************************************
INCLUDE "HARDWARE.INC"
INCLUDE "SOUND/AUDIO.INC"

def MainRAM equ $C000
def OAMRAM equ MainRAM+$100
def ObjRAM equ MainRAM+$200
def HBJOAM equ ObjRAM+$000

def OAMData equ $FE00
def OAMSize equ $A0

def HDLEN	equ 18

;**********************************************************************************************
;* Object system constants                                                                     *
;**********************************************************************************************
;Sprite tile base numbers.  Sprite tiles live at $8000-$898F; BG tiles start at $9000.
def TILE_HBJ		equ $00		;24 tiles

;Enemy tiles share one block, $18-$3B (36 tiles), for all three worlds: a level
;loads only its own world's enemies, so the new set writes over the old one and
;no VRAM is wasted.  $3C-$82 is therefore free for other sprite art.
def TILE_ENEMY_END	equ $3C		;One past the last enemy tile
def TILE_APPLE		equ $18		;8 tiles  (world 1)
def TILE_PUMPKIN	equ $20		;10 tiles
def TILE_BANANA		equ $2A		;18 tiles
def TILE_CRAB		equ $18		;11 tiles (world 2)
def TILE_CLAM		equ $23		;6 tiles
def TILE_ORANGE		equ $29		;19 tiles
def TILE_GUMMYB		equ $18		;15 tiles (world 3)
def TILE_GUMMYW	equ $27		;4 tiles
def TILE_TOMATO		equ $2B		;16 tiles
;Every world's set must fit inside the shared block
ASSERT TILE_BANANA + 18 <= TILE_ENEMY_END, "world 1 enemy tiles overrun the shared block"
ASSERT TILE_ORANGE + 19 <= TILE_ENEMY_END, "world 2 enemy tiles overrun the shared block"
ASSERT TILE_TOMATO + 16 <= TILE_ENEMY_END, "world 3 enemy tiles overrun the shared block"

def TILE_COIN		equ $83
def TILE_HEART		equ $84
def TILE_LASER		equ $85
def TILE_DOT		equ $86
def TILE_PLATU		equ $87
def TILE_PLATV		equ $88
def TILE_LASERGUN	equ $8A
def TILE_EXPLODE	equ $8B		;14 tiles

;HUD window tiles.  HUD.GFX holds two tiles (heart, then coin); the font tiles
;are copied next to them, so one window map can reach all of them.
def HUD_TILE_HEART	equ $A0	;$8A00: HUD.GFX tile 0
def HUD_TILE_COIN	equ $A1	;$8A10: HUD.GFX tile 1
def HUD_TILE_DIGIT0	equ $A2	;$8A20: font '0'-'9'
def HUD_TILE_BLANK	equ $AC	;$8AC0: font space, used to blank a digit
def HUD_MAP	equ $9C00		;Window tile map (LCDC bit 6)
def HUD_ROW_Y	equ 136		;Window top: one tile row along the bottom edge

;Object type IDs (also index ObjFramesList / ObjTypeTable)
def OBJ_PLAYER		equ 0
def OBJ_APPLE		equ 1
def OBJ_PUMPKIN		equ 2
def OBJ_BANANA		equ 3
def OBJ_CRAB		equ 4
def OBJ_CLAM		equ 5
def OBJ_ORANGE		equ 6
def OBJ_GUMMYBEAR	equ 7
def OBJ_GUMMYWORM	equ 8
def OBJ_TOMATO		equ 9
def OBJ_COIN		equ 10
def OBJ_HEART		equ 11
def OBJ_LASER		equ 12
def OBJ_DOT			equ 13
def OBJ_PLATFORM_U	equ 14
def OBJ_PLATFORM_V	equ 15
def OBJ_LASERGUN	equ 16
def OBJ_LASER_SHOT	equ 17		;Laser projectile (spawned by the B button)
def OBJ_EXPLODE		equ 18		;Explosion animation
def OBJ_TYPE_COUNT	equ 19

def OBJ_NONE		equ $FF
def OBJ_COUNT		equ 16		;Number of live object slots

;Object streaming.  A level's placement list may hold far more records than
;there are slots: a record is only given a slot while it sits inside this
;window around the camera, and hands its slot back once it leaves.
def OBJ_SCAN_PER_FRAME	equ 4	;Placement records examined each frame
def OBJ_WINDOW_BACK	equ 48	;Pixels kept alive behind the camera's left edge
def OBJ_WINDOW_AHEAD	equ 224	;Pixels spawned ahead of it
def OBJ_REC_MAX		equ 256	;Records the spent map remembers (indices are 8-bit)

;Object structure (17 bytes)
def O_TYPE		equ 0
def O_FLAGS		equ 1
def O_X			equ 2
def O_XF		equ 4
def O_Y			equ 5
def O_YF		equ 7
def O_VX		equ 8
def O_VY		equ 10
def O_FRAME		equ 12
def O_TIMER		equ 13
def O_EXTRA		equ 14
def O_REC		equ 15		;Placement record this slot came from
def O_SIZE		equ 16

;O_FLAGS bits
def OF_FACELEFT	equ %10000000
def OF_DYING	equ %01000000
def OF_INVULN	equ %00100000	;Just hit: shows the dead frame, cannot be hurt
def OF_HP_MASK	equ %00000111	;Bosses keep their remaining hits here

;ObjTypeTable entry (9 bytes)
def OT_FRAMES	equ 0		;word: frame list pointer
def OT_W		equ 2		;width in tiles
def OT_H		equ 3		;height in tiles
def OT_BEHAV	equ 4		;low nibble = behavior, high nibble = flags
def OT_SPEED	equ 5		;8.8 fraction (e.g. $80 = 0.5 px/frame)
def OT_ANIM		equ 6		;number of walking/swimming frames
def OT_DEAD		equ 7		;frame to show while dying
def OT_RANGE	equ 8		;patrol leg in tiles (see ResetObjPatrol)

;Behaviors (low nibble of OT_BEHAV)
def OBJ_B_PLAYER	equ 0
def OBJ_B_WALK		equ 1
def OBJ_B_SWIM		equ 2
def OBJ_B_WORM		equ 3
def OBJ_B_ITEM		equ 4
def OBJ_B_PLATFORM	equ 5		;Arrow platform: moves up and down, solid to the player
def OBJ_B_LASER		equ 6		;Laser projectile
def OBJ_B_EXPLODE	equ 7		;Explosion animation

;Type flags (high nibble of OT_BEHAV)
def OTF_DESTRUCTIBLE	equ %00010000
def OTF_PICKUP			equ %00100000
def OTF_HAZARD			equ %10000000

;Object placement record: db type, xTile, yTile, flags
def PF_NEG		equ %00000001	;Start moving left (or up for worms)

def OBJ_ANIM_DELAY	equ 12
def OBJ_DEATH_DELAY	equ 15

;Object field access.  DE = object slot (Objects + n * O_SIZE).  Every access below
;leaves HL, BC and DE unchanged, and uses whichever of these is shortest:
;  Offset 0-3:  inc de xN / ld a,[de] / dec de xN            (1-7 bytes, no flags changed)
;  Offset 4+:   push hl / ld hl,O_xx / add hl,de / ... / pop hl   (7 bytes, changes carry)
;  Offset 4+ where the carry flag is still needed afterwards (16-bit position math):
;               push hl / ld h,d / ld l,e / set n,l ... / pop hl  (no flags changed)
;               The set form works because each slot starts on a 16-byte boundary, so
;               DE + offset = DE with the offset's bits set.  The ASSERT after the
;               Objects array stops the build if that ever stops being true.
;The old form (push hl / ld h,d / ld l,e / inc hl xN / ... / pop hl) cost 5+N bytes.


;Player physics
def Gravity			equ $0020		;0.125 px/frame^2 (8.8)
def JumpSpeed		equ $FD40		;-2.75 px/frame (8.8)
def MaxFallSpeed	equ $0400		;4.0 px/frame (8.8)
def DeathJumpSpeed	equ $FD00		;-3.0 px/frame (8.8), the death hop
def ShotSpeed		equ $0400		;4.0 px/frame (8.8)
def MaxShots		equ 3			;Projectiles allowed on screen at once
def TopMargin		equ 32			;How far above the screen he may jump
def MaxHearts		equ 3
def BossHP			equ 5
def HurtFrames		equ 60			;Invincible frames after a hit
def ShootFrames		equ 12			;Frames the shoot pose is held
def BossInvulnFrames equ 30			;Frames a hit boss shows its dead frame
def PSTATE_NORMAL	equ 0
def PSTATE_DEAD		equ 1
def ConveyorSpeed	equ $0080		;0.5 px/frame (8.8)
def ColOffL			equ 4			;Collision box left inset
def ColOffR			equ 19			;Collision box right inset (left + 15)
def ColOffB			equ 23			;Collision box bottom inset (top + 23)

;Collision types (values in GrassColl/WaterColl/FactoryColl)
def CollEmpty		equ 0
def CollSolid		equ 1
def CollDeadly		equ 2			;Instant death - lose all lives
def CollConveyorL	equ 3			;Conveyor belt pushing left
def CollConveyorR	equ 4			;Conveyor belt pushing right

;$0000-$003F: Reset vectors (unused)
SECTION "Reset $0000", ROM0[$0000]
RST_00:
	jp $0100

SECTION "Reset $0008", ROM0[$0008]
RST_08:
	jp $0100
	
SECTION "Reset $0010", ROM0[$0010]
RST_10:
	jp $0100

SECTION "Reset $0018", ROM0[$0018]
RST_18:
	jp $0100
	
SECTION "Reset $0020", ROM0[$0020]
RST_20:
	jp $0100
	
SECTION "Reset $0028", ROM0[$0028]
RST_28:
	jp $0100
	
SECTION "Reset $0030", ROM0[$0030]
RST_30:
	jp $0100
	
SECTION "Reset $0038", ROM0[$0038]
RST_38:
	jp $0100

SECTION "V-Blank IRQ Vector", ROM0[$0040]
VCTR_DRAW:
	reti

SECTION "STAT Vector", ROM0[$0048]
VCTR_STAT:
	reti

SECTION "TimerSec Vector", ROM0[$0050]
VCTR_TIMER:
	reti
	
SECTION "Serial Vector", ROM0[$0058]
VCTR_SERIAL:
	reti
	
SECTION "Joypad Vector", ROM0[$0060]
VCTR_JOYPAD:
	reti
	
;$0100-$0103: Startup handler
SECTION "Start", ROM0[$0100]
nop
jp Main

;$0104-$0133: Nintendo logo
DB $CE, $ED, $66, $66
DB $CC, $0D, $00, $0B
DB $03, $73, $00, $83
DB $00, $0C, $00, $0D
DB $00, $08, $11, $1F
DB $88, $89, $00, $0E
DB $DC, $CC, $6E, $E6
DB $DD, $DD, $D9, $99
DB $BB, $BB, $67, $63
DB $6E, $0E, $EC, $CC
DB $DD, $DC, $99, $9F
DB $BB, $B9, $33, $3E

;$0134-$0142: Title
DB "HAMBURGER JONES"						

;$0143: GBC compatibility flag
DB $00											;$00 = Mono

;$0144-$0145: Licensee code (new)
DB "SW"											;SW = Swift

;$0146: SGB compatibility flag
DB $00											;$00 = No SGB function

;$0147: Cartridge type
DB $01											;$00 = ROM only

;$0148: ROM size
DB $00											;$00 = 32kb (256 KiB)

;$0149: RAM size
DB $00											;$00 = No RAM

;$014A: Destination code
DB $01											;$01 = Other

;$014B: Licensee code (old)
DB $33											;$33 = Redirect to new

;$014C: ROM version number
DB $00											;$00 = V1.0

;$014D: Header checksum (Needs to be patched)
DB $00

;$014E-$014F: Global checksum (Needs to be patched)
DB $00
DB $00

;**********************************************************************************************
;*                               Main section                                                 *
;**********************************************************************************************
;$0150: Start of the main section

Main:
	ld sp, $FFFE						;Startup with a valid stack

.ResetScrollXY
	xor a							;Set register A to 0 with exclusive OR
	ld [rSCX], a					;Set SCX to 0
	ld [rSCY], a					;Set SCY to 0

.WaitVBL							;Wait for V-Blank (145 frames)
	call WaitVBL
	
.ScreenOff
	xor a
	ld [rLCDC], a
	
.SetPalette
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
CopyData:

.InitLogo							;Decompress and load logo image tiles
	ld hl, LogoTiles
	ld de, $8000
	call Unpack
	
.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	
	ld hl, $C000					;"Clean up" work RAM
	ld bc, $DFFF - $C000
	call Clear
	
.InitLogoMap
	ld hl, CopyNum
	ld [hl], 21						;Tile skip amount (no more registers available)
	ld hl, $98A4
	ld de, LogoMap
	ld b, 7							;Number of columns
	ld c, 11						;Number of rows
	call CopyMap
	
CopyDMARoutine:
  ld  hl, DMARoutine
  ld  b, DMARoutineEnd - DMARoutine ; Number of bytes to copy
  ld  c, LOW(hOAMDMA) ; Low byte of the destination address
.copy
  ld  a, [hli]
  ldh [c], a
  inc c
  dec b
  jr  nz, .copy
  
.InitMusic							;Initialize the sound engine
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, MUS_EMPTY
	call AudioROM+$00				;Call sound init routine

.ScreenOn
	ld a, %10010001					;Turn on screen and BG layer, set bank to $8000
	ld [rLCDC], a
	
	jp Splash

;Splash screen (Swift logo)
Splash:
.SetTimerSec
	ld a, 5
	ld [TimerSec], a
	ld a, 60
	ld [TimerFrames], a
	
.WaitLoop							;Wait until the timer is done
	call SplashInput				;Skip the timer if button is pressed
	ld a, [TimerSec]
	or a
	jp z, Intro
	call WaitFrameTick
	ld a, [TimerFrames]				;Check every frame
	dec a
	ld [TimerFrames], a
	or a
	jr nz, .WaitLoop
	ld a, [TimerSec]
	dec a
	ld [TimerSec], a
	or a
	jp z, Intro
	ld a, 60
	ld [TimerFrames], a
	jr .WaitLoop

SplashInput:
	ld a, %00010000						;Check A, B, Start & Select
    ldh [rJOYP], a
    ldh a, [rJOYP]
    ldh a, [rJOYP]						;Multiple read to prevent input lag
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
	cpl
    and %00001111
	ld [CurInputB], a
    ld d, a
	
	ld a, d
	or a								;Any button skips the logo
	jr z, .Released

	ld a, [StartPrev]
	or a
	jr nz, .PressedAlready
	
	ld a, 1
	ld [StartPrev], a
	
	xor a
	ld [TimerSec], a
	ld [TimerFrames], a

	jp Intro
	
.PressedAlready
	ld a, 1
	ld [StartPrev], a
	ret
	
.Released
	xor a
	ld [StartPrev], a
	ret

;Intro sequence
Intro:
	jp IntroStart
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	xor a							;Reset the scroll (may be non-zero after a level)
	ld [rSCX], a
	ld [rSCY], a
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	

.InitIntro							;Decompress and load intro scene 1 image tiles
	ld hl, Intro1Tiles
	ld de, $8000
	call Unpack
	
.InitFont							;Load font tiles
	ld hl, $8A00					;Address in VRAM
	ld de, FontTiles				;Start offset of tile data
	ld bc, FontTilesEnd - FontTiles	;Total size of tile data
	call CopyFont

.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	
.InitIntroMap
	ld hl, CopyNum
	ld [hl], 12						;Tile skip amount (no more registers available)
	ld hl, $9800
	ld de, Intro1Map
	ld b, 14						;Number of columns
	ld c, 20						;Number of rows
	call CopyMap

.InitIntroText						;Display intro scene 1 text
	ld hl, $99C0					;Address in VRAM
	ld de, TextIntro1
	call CopyTextIntro
	
.ScreenOn
	ld a, %10010001					;LCD on, BG on, tiles $8000, sprites off
	ld [rLCDC], a
									;Temporarily disable input
.SetTimerSec
	ld a, 5
	ld [TimerSec], a
	ld a, 60
	ld [TimerFrames], a
	
.PlayIntroSong						;Play intro music
	ld a, MUS_STORY
	call LoadMusic
	
.WaitLoop							;Wait until the timer is done
	call IntroInput					;Skip the timer if button is pressed
	ld a, [TimerSec]
	or a
	jp z, Title
	call WaitFrameTick
	ld a, [TimerFrames]				;Check every frame
	dec a
	ld [TimerFrames], a
	or a
	jr nz, .WaitLoop
	ld a, [TimerSec]
	dec a
	ld [TimerSec], a
	or a
	jp z, Title
	ld a, 60
	ld [TimerFrames], a
	jr .WaitLoop

IntroInput:
	ld a, %00010000						;Check A, B, Start & Select
    ldh [rJOYP], a
    ldh a, [rJOYP]
    ldh a, [rJOYP]						;Multiple read to prevent input lag
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
	cpl
    and %00001111
	ld [CurInputB], a
    ld d, a
	
	ld a, d
	and JOYP_START						;If input, then continue		
	jr z, .Released

	ld a, [StartPrev]
	or a
	jr nz, .PressedAlready
	
	ld a, 1
	ld [StartPrev], a
	
	xor a
	ld [TimerSec], a
	ld [TimerFrames], a

	jp Title
	
.PressedAlready
	ld a, 1
	ld [StartPrev], a
	ret
	
.Released
	xor a
	ld [StartPrev], a
	ret

;Title screen
Title:
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	xor a							;Reset the scroll (may be non-zero after a level)
	ld [rSCX], a
	ld [rSCY], a
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	

.InitTitle							;Decompress and load title image tiles
	ld hl, TitleTiles
	ld de, $8000
	call Unpack

.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	
.InitTitleMap
	ld hl, CopyNum
	ld [hl], 12						;Tile skip amount (no more registers available)
	ld hl, $9800
	ld de, TitleMap
	ld b, 18						;Number of columns
	ld c, 20						;Number of rows
	call CopyMap
	
.ScreenOn
	ld a, %10010001					;LCD on, BG on, tiles $8000, sprites off
	ld [rLCDC], a
	
.ResetScore							;New game: Reset score to 0 and lives to 3 (maximum)
	xor a
	ld [Score], a
	ld a, MaxHearts
	ld [Hearts], a
	
									;Temporarily disable input
.SetTimerSec
	ld a, 1
	ld [TimerSec], a
	ld a, 60
	ld [TimerFrames], a
	
.PlayTitleSong						;Play title music
	ld a, MUS_TITLE
	call LoadMusic

.TitleLoop							;Wait for Start to be pressed
	call TitleInput
	call AudioFrame
	call WaitFrameTick
	jr .TitleLoop
	
TitleInput:
	ld a, %00010000					;Check A, B, Start & Select
    ldh [rJOYP], a
    ldh a, [rJOYP]
    ldh a, [rJOYP]					;Multiple read to prevent input lag
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
	cpl
    and %00001111
	ld [CurInputB], a
    ld d, a
	
	ld a, d
	and JOYP_START						;If input, then continue		
	jr z, .Released

	ld a, [StartPrev]
	or a
	jr nz, .PressedAlready
	
	ld a, 1
	ld [StartPrev], a
	jp Level11
	
.PressedAlready
	ld a, 1
	ld [StartPrev], a
	ret

.Released
	xor a
	ld [StartPrev], a
	ret

;Level 1-1
Level11:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	xor a							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel1GFX				;Initialize graphics
	call PlayLevel1Song				;Play music
	
	;Level dimensions
	ld a, 140
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for grass levels
	ld hl, GrassColl
	call SetCollTable
	
	;Unpack level 1-1 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level11RLE
	ld de, LevelBuf
	ld bc, 2520
	call RLE_Unpack
	jp LevelInit
	
;Level 1-2
Level12:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 1							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel1GFX				;Initialize graphics
	call PlayLevel1Song				;Play music
	
	;Level dimensions
	ld a, 140
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for grass levels
	ld hl, GrassColl
	call SetCollTable
	
	;Unpack level 1-2 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level12RLE
	ld de, LevelBuf
	ld bc, 2520
	call RLE_Unpack
	jp LevelInit

;Level 1-3
Level13:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 2							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel1GFX				;Initialize graphics
	call PlayLevel1Song				;Play music
	
	;Level dimensions
	ld a, 140
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for grass levels
	ld hl, GrassColl
	call SetCollTable
	
	;Unpack level 1-3 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level13RLE
	ld de, LevelBuf
	ld bc, 2520
	call RLE_Unpack
	jp LevelInit

;Level 2-1
Level21:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 3							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel2GFX				;Initialize graphics
	call PlayLevel2Song				;Play music
	
	;Level dimensions
	ld a, 114
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for water levels
	ld hl, WaterColl
	call SetCollTable
	
	;Unpack level 2-1 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level21RLE
	ld de, LevelBuf
	ld bc, 2052
	call RLE_Unpack
	jp LevelInit

;Level 2-2
Level22:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 4							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel2GFX				;Initialize graphics
	call PlayLevel2Song				;Play music
	
	;Level dimensions
	ld a,114
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for water levels
	ld hl, WaterColl
	call SetCollTable
	
	;Unpack level 2-2 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level22RLE
	ld de, LevelBuf
	ld bc, 2052
	call RLE_Unpack
	jp LevelInit

;Level 3-1
Level31:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 5							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel3GFX				;Initialize graphics
	call PlayLevel3Song				;Play music
	
	;Level dimensions
	ld a, 108
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for factory levels
	ld hl, FactoryColl
	call SetCollTable
	
	;Unpack level 3-1 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level31RLE
	ld de, LevelBuf
	ld bc, 1944
	call RLE_Unpack
	jp LevelInit

;Level 3-2
Level32:
	call WaitVBL
	ld a,[rLCDC]
	
	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop
	
	ld a, %11100100
	ld [rBGP], a					;Set background palette
	
	ld a, 6							;Set level number flag
	ld [LevelNum], a
	
	call InitLevel3GFX				;Initialize graphics
	call PlayLevel3Song				;Play music
	
	;Level dimensions
	ld a, 153
	ld [LevelW], a
	ld a, 18
	ld [LevelH], a
	
	;Collision list for factory levels
	ld hl, FactoryColl
	call SetCollTable
	
	;Unpack level 3-2 tilemap to buffer
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, Level32RLE
	ld de, LevelBuf
	ld bc, 2754
	call RLE_Unpack
	jp LevelInit
	
LevelInit:
	;Camera reset
	xor a
	ld [CameraX], a
	ld [CameraX+1], a
	ld [CameraTile], a
	ld [ColPending], a
	ld [rSCX], a
	ld [rSCY], a
	
	;A new stage starts without the laser power-up
	ld a, [Status]
	and %01111111
	ld [Status], a
	;Initialize the player variables
	xor a
	ld [PlayerState], a
	ld [InvulnTimer], a
	ld [ShootTimer], a
	ld [ShotPrev], a
	ld [PauseFlag], a
	
	;Work out where the player and camera are allowed to stop
	call InitLevelLimits
	call BuildRowPtrs

	;Set up this level's enemies and items
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	call InitObjects
	call SpawnLevelObjects

	;Draw initial columns
	ld d, 0
.preDraw
	push de
	call DrawColumnDirect
	pop de
	inc d
	ld a, d
	cp 21
	jr nz, .preDraw

	;HUD window: one tile row along the bottom edge, tile map $9C00
	ld a, HUD_ROW_Y
	ld [rWY], a
	ld a, 7
	ld [rWX], a
	;Blank the whole window row, so the HUD sits on plain white in every
	;world instead of on the level's own empty tile
	ld hl, HUD_MAP
	ld b, 32
	ld a, HUD_TILE_BLANK
.clearHUDRow
	ld [hli], a
	dec b
	jr nz, .clearHUDRow
	call UpdateHUD					;Show the starting hearts and coins
	
	;LCD on, window map $9C00 and on, BG $9800, tiles $8800 signed
	ld a, %11100011
	
	ld [rLCDC], a
	
.InitPlayerSpeed
	ld hl, PlayerSpeed
	ld de, $0120					;1.25
	ld a, d
	ld [hli], a
	ld a, e
	ld [hl], a
	
.SetPal
	ld a, %11010010					;Set sprite palette - white, light gray, and black
	ld [rOBP0], a
	
	xor a							;0 value to fill in
	ld b, OAMSize					;Size of OAM
	ld hl, OAMData					;Address of OAM data
	call ClearOAM

.InitObj
	ld a, 20
	ld [PlayerX+1], a				;Low byte of world X
	ld [PlayerY+1], a				;Low byte of world Y
	xor a
	ld [PlayerX], a
	ld [PlayerY], a
	ld [PlayerXFrac], a				;Sub-pixel X
	ld [PlayerYFrac], a				;Sub-pixel Y
	call InitObjSprites
	call UpdatePlayerSprite			;Set the initial on-screen sprite position
	
	xor a
	ld [PlayerAnim], a
	
	jp LevelMainLoop
	
;Work out where the player and camera are allowed to stop
InitLevelLimits:
	;HL = level width in pixels (LevelW * 8)
	ld a, [LevelW]
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	;PlayerMaxX = width - 24 (player is 3 tiles wide)
	ld a, l
	sub 24
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [PlayerMaxX], a				;Low
	ld a, h
	ld [PlayerMaxX+1], a			;High
	;CameraMaxX = width - 160 (one screen wide)
	ld a, [LevelW]
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	sub 160
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [CameraMaxX], a				;Low
	ld a, h
	ld [CameraMaxX+1], a			;High
	;PlayerMaxY = height * 8 - 24 (player is 3 tiles tall)
	ld a, [LevelH]
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	sub 24
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [PlayerMaxY], a				;Low
	ld a, h
	ld [PlayerMaxY+1], a			;High
	ret

;Load the sprite tiles that every stage needs: the player, the pickups, the
;laser gun and its shot, the explosion, and the HUD icons with the font digits
;the bottom window draws.  Enemy tiles come from the world routines.
;All sprite tiles fit below $9000, so the BG tiles do not overlap them.
InitSpriteGFX:
	ld hl, $8000 + TILE_HBJ * 16
	ld de, HBJTiles
	ld bc, HBJTilesEnd - HBJTiles
	call Copy
	ld hl, $8000 + TILE_COIN * 16
	ld de, ItemTiles
	ld bc, ItemTilesEnd - ItemTiles
	call Copy
	ld hl, $8000 + TILE_LASERGUN * 16
	ld de, LaserGunTiles
	ld bc, LaserGunTilesEnd - LaserGunTiles
	call Copy
	ld hl, $8000 + TILE_EXPLODE * 16
	ld de, ExplodeTiles
	ld bc, ExplodeTilesEnd - ExplodeTiles
	call Copy
	;HUD icons, then font '0'-'9', then the font space tile
	ld hl, $8000 + HUD_TILE_HEART * 16
	ld de, HUDTiles
	ld bc, HUDTilesEnd - HUDTiles
	call Copy
	ld hl, $8000 + HUD_TILE_DIGIT0 * 16
	ld de, FontTiles + 16 * 8
	ld bc, 10 * 8
	call CopyFont
	ld hl, $8000 + HUD_TILE_BLANK * 16
	ld de, FontTiles
	ld bc, 8
	call CopyFont
	ret

InitLevel1GFX:	
	ld hl, GrassTiles				;Decompress and load grass level tiles
	ld de, $9000
	call Unpack
	
.InitSprites
	call InitSpriteGFX				;Player, items, HUD and font
	call InitLevel1EnemyGFX			;Only this world's enemies
	
.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ret
	
PlayLevel1Song:						;Play level 1 music
	ld a, MUS_FOREST
	call LoadMusic
	ret
	
InitLevel2GFX:	
	ld hl, WaterTiles				;Decompress and load water level tiles
	ld de, $9000
	call Unpack
	
.InitSprites
	call InitSpriteGFX				;Player, items, HUD and font
	call InitLevel2EnemyGFX			;Only this world's enemies
	
.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ret
	
PlayLevel2Song:						;Play level 2 music
	ld a, MUS_WATER
	call LoadMusic
	ret

InitLevel3GFX:	
	ld hl, FactoryTiles				;Decompress and load factory level tiles
	ld de, $9000
	call Unpack
	
.InitSprites
	call InitSpriteGFX				;Player, items, HUD and font
	call InitLevel3EnemyGFX			;Only this world's enemies
	
.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ret
	
PlayLevel3Song:						;Play level 3 music
	ld a, MUS_FACTORY
	call LoadMusic
	ret
	
LevelMainLoop:
	call ReadPadDpad
	call ReadPadButtons
	call CheckPause					;Start pauses the game
	ld a, [PlayerState]
	cp PSTATE_DEAD
	jr z, .dying
	call LevelInput					;Control the player
	call PlayerPhysics				;Gravity, vertical movement + collision
	call ResolvePlayerPlatforms		;Stand on the arrow platforms
	call ConveyorPush				;Move him along any conveyor belt
	call CheckLethal				;Deadly tiles cost everything
	call UpdateObjects				;Move enemies/items, test player collision
	call CheckFall					;Restart if he fell out of the stage
	call CheckLevelExit				;Advance when he touches the right edge
	jr .frame
.dying
	call UpdateDeath				;Pop up, then fall through the stage
	call UpdateObjects
.frame
	call AnimPlayer
	call FollowPlayer				;Scroll the camera with the player
	call UpdatePlayerSprite			;Player screen pos = world pos - camera
	call QueueColumns				;Buffer any newly exposed level column
	call AudioFrame					;Keep music/SFX going
	call WaitFrameTick				;at VBlank start
	call CopyPendingCol
	call UpdateHUD					;Keep the bottom window current
	ld a,[CameraX]					;SCX = low byte (wraps at 256, VRAM is circular)
	ld [rSCX],a
	call BuildShadowOAM
	ld a, HIGH(OAMRAM)
	call hOAMDMA
	jr LevelMainLoop

AudioFrame:
	ld a,1
	ld [CurBank],a
	;call SwitchBank				;Audio + levels share bank 1
	call AudioROM+$0C			;Play music
	call AudioROM+$0F			;Play sound effects
	ret

;Read the D-pad and move the player around
LevelInput:
	ld a, [CurInputA]
	and %00000011					;Only left/right move him
	or a
	jr z, .Stand

	ld a, 1
	ld [PlayerAnim], a				;Walk animation while moving

.CheckLeft
	ld a, [CurInputA]
	bit 1, a						;Left
	jr z, .CheckRight
	call FaceLeft
	call GetSpeedNeg
	call MovePlayerX
	call ResolvePlayerXLeft
	call ClampPlayerX
.CheckRight
	ld a, [CurInputA]
	bit 0, a						;Right
	jr z, .CheckA
	call FaceRight
	call GetSpeedPos
	call MovePlayerX
	call ResolvePlayerXRight
	call ClampPlayerX
	jr .CheckA
.Stand
	xor a
	ld [PlayerAnim], a				;Stand still
.CheckA								;A
	call CheckJump
.CheckB								;B
	call CheckShoot
	ret
	
;DE = +PlayerSpeed (8.8 fixed point)
GetSpeedPos:
	ld a, [PlayerSpeed]
	ld d, a
	ld a, [PlayerSpeed+1]
	ld e, a
	ret

;DE = -PlayerSpeed (16-bit two's complement)
GetSpeedNeg:
	ld a, [PlayerSpeed+1]
	cpl
	add 1
	ld e, a
	ld a, [PlayerSpeed]
	cpl
	adc 0
	ld d, a
	ret

;Add signed 8.8 speed DE to PlayerX:PlayerXFrac (24-bit position)
MovePlayerX:
	ld a, [PlayerXFrac]
	add e
	ld [PlayerXFrac], a
	ld a, [PlayerX+1]
	adc d
	ld [PlayerX+1], a
	ld a, [PlayerX]
	adc 0
	bit 7, d						;Sign-extend the speed into the high byte
	jr z, .Store
	dec a
.Store
	ld [PlayerX], a
	ret
	
;Add signed 8.8 speed DE to PlayerY:PlayerYFrac (24-bit position)
MovePlayerY:
	ld a, [PlayerYFrac]
	add e
	ld [PlayerYFrac], a
	ld a, [PlayerY+1]
	adc d
	ld [PlayerY+1], a
	ld a, [PlayerY]
	adc 0
	bit 7, d
	jr z, .Store
	dec a
.Store
	ld [PlayerY], a
	ret

;Keep the player inside the level (X)
ClampPlayerX:
	ld a, [PlayerX]
	and %10000000					;Negative? (walked off the left edge)
	jr z, .CheckMax
	xor a
	ld [PlayerX], a
	ld [PlayerX+1], a
	ld [PlayerXFrac], a
	ret
.CheckMax
	ld a, [PlayerX]
	ld d, a
	ld a, [PlayerX+1]
	ld e, a
	ld a, [PlayerMaxX+1]
	ld h, a
	ld a, [PlayerMaxX]
	ld l, a
	ld a, d
	cp h
	jr c, .Done
	jr nz, .ClampMax
	ld a, e
	cp l
	jr c, .Done
	jr z, .Done
.ClampMax
	ld a, l
	ld [PlayerX+1], a
	ld a, h
	ld [PlayerX], a
	xor a
	ld [PlayerXFrac], a
.Done
	ret

;A button jump (edge triggered, only from the ground)
CheckJump:
	ld a, [CurInputB]
	and JOYP_A
	jr z, .Released
	ld a, [JumpPrev]
	or a
	jr nz, .Done					;Still held down
	ld a, 1
	ld [JumpPrev], a
	ld a, [PlayerGround]
	or a
	jr z, .Done						;Can't jump in mid-air
	ld a, HIGH(JumpSpeed)
	ld [PlayerVelY], a
	ld a, LOW(JumpSpeed)
	ld [PlayerVelY+1], a
	xor a
	ld [PlayerGround], a
	ret
.Released
	xor a
	ld [JumpPrev], a
.Done
	ret

;Fire the laser on a B press, while the power-up is held
CheckShoot:
	ld a, [CurInputB]
	and JOYP_B
	jr z, .Released
	ld a, [ShotPrev]
	or a
	ret nz
	ld a, 1
	ld [ShotPrev], a
	ld a, [Status]
	and %10000000				;Got the laser?
	ret z
	call FireLaser
	ret
.Released
	xor a
	ld [ShotPrev], a
	ret

;Put one laser projectile in a free object slot, aimed the way he faces.  The projectile
;has no placement record, so its slot is freed directly when it is done.
FireLaser:
	call ShotSound
	call CountShots
	ret c							;Three shots out already: wait for one to land
	call FindFreeObjSlot
	ret c							;Every slot busy: the shot is lost
	ld a, ShootFrames
	ld [ShootTimer], a				;Briefly hold the shoot pose
	ld a, OBJ_LASER_SHOT
	ld [de], a		;de + O_TYPE
	ld a, $FF
	ld [ShotColPrev], a			;Scan for targets on the first frame
	xor a
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	push hl
	ld h, d
	ld l, e
	set 2, l		;de + O_XF
	ld [hl], a
	ld l, e
	set 0, l
	set 1, l
	set 2, l		;de + O_YF
	ld [hl], a
	ld l, e
	set 2, l
	set 3, l		;de + O_FRAME
	ld [hl], a
	ld l, e
	set 0, l
	set 2, l
	set 3, l		;de + O_TIMER
	ld a, OBJ_ANIM_DELAY
	ld [hl], a
	ld l, e
	set 1, l
	set 2, l
	set 3, l		;de + O_EXTRA
	xor a
	ld [hl], a
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	set 3, l		;de + O_REC
	ld a, $FF
	ld [hl], a
	ld l, e
	set 0, l
	set 2, l		;de + O_Y
	xor a
	ld [hl], a
	ld l, e
	set 1, l
	set 2, l		;de + O_Y + 1
	ld a, [PlayerY+1]
	add 8							;His chest
	ld [hl], a
	ld l, e
	set 1, l
	set 3, l		;de + O_VY
	xor a
	ld [hl], a
	ld l, e
	set 0, l
	set 1, l
	set 3, l		;de + O_VY + 1
	ld [hl], a
	pop hl
	;Aim it the way he faces
	ld a, [HBJOAM+7]
	bit 7, a
	jr nz, .Left
	;Right: leave from his front edge, travelling right
	ld a, [PlayerX+1]
	add 20
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l		;de + O_X + 1
	ld [hl], a
	pop hl
	ld a, [PlayerX]
	adc 0
	push hl
	ld h, d
	ld l, e
	set 1, l		;de + O_X
	ld [hl], a
	pop hl
	push hl
	ld h, d
	ld l, e
	set 3, l		;de + O_VX
	ld a, HIGH(ShotSpeed)
	ld [hl], a
	set 0, l		;de + O_VX + 1
	ld a, LOW(ShotSpeed)
	ld [hl], a
	pop hl
	ret
.Left
	ld a, [PlayerX+1]
	add 2
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l		;de + O_X + 1
	ld [hl], a
	pop hl
	ld a, [PlayerX]
	adc 0
	push hl
	ld h, d
	ld l, e
	set 1, l		;de + O_X
	ld [hl], a
	pop hl
	push hl
	ld h, d
	ld l, e
	set 3, l		;de + O_VX
	ld a, HIGH(-ShotSpeed)
	ld [hl], a
	set 0, l		;de + O_VX + 1
	ld a, LOW(-ShotSpeed)
	ld [hl], a
	pop hl
	ret

;Gravity + vertical movement + collision
PlayerPhysics:
	;PlayerVelY += Gravity (16-bit signed 8.8)
	ld a, [PlayerVelY+1]
	add LOW(Gravity)
	ld [PlayerVelY+1], a
	ld a, [PlayerVelY]
	adc HIGH(Gravity)
	ld [PlayerVelY], a
	;Clamp falling speed to MaxFallSpeed
	bit 7, a
	jr nz, .Move					;Still moving up, nothing to clamp
	ld a, [PlayerVelY]
	cp HIGH(MaxFallSpeed)
	jr c, .Move
	jr nz, .Clamp
	ld a, [PlayerVelY+1]
	cp LOW(MaxFallSpeed)
	jr c, .Move
	jr z, .Move
.Clamp
	ld a, HIGH(MaxFallSpeed)
	ld [PlayerVelY], a
	ld a, LOW(MaxFallSpeed)
	ld [PlayerVelY+1], a
.Move
	ld a, [PlayerVelY]
	ld d, a
	ld a, [PlayerVelY+1]
	ld e, a
	call MovePlayerY
	call ResolvePlayerY
	call CheckGround
	ret

;Work out the player collision box in tile coordinates
CalcPlayerBox:
	;PlayerColL = (PlayerX + ColOffL) >> 3
	ld a, [PlayerX+1]
	add ColOffL
	ld l, a
	ld a, [PlayerX]
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [PlayerColL], a
	;PlayerColR = (PlayerX + ColOffR) >> 3
	ld a, [PlayerX+1]
	add ColOffR
	ld l, a
	ld a, [PlayerX]
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [PlayerColR], a
	;PlayerRowT = PlayerY >> 3
	ld a, [PlayerY]
	ld h, a
	ld a, [PlayerY+1]
	ld l, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [PlayerRowT], a
	;PlayerRowB = (PlayerY + ColOffB) >> 3
	ld a, [PlayerY+1]
	add ColOffB
	ld l, a
	ld a, [PlayerY]
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [PlayerRowB], a
	ret

;Push the player out of any solid tile on his left edge
ResolvePlayerXLeft:
	ld a, [PlayerY]
	bit 7, a
	ret nz							;Above the top of the screen: no tiles up there
	call CalcPlayerBox
	ld a, [PlayerColL]
	ld b, a
	ld a, [PlayerRowT]
	ld c, a
.Loop
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .Hit
	inc c
	ld a, [PlayerRowB]
	cp c
	jr nc, .Loop
	ret
.Hit
	;PlayerX = (PlayerColL + 1) * 8 - ColOffL
	inc b
	ld h, 0
	ld l, b
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	sub ColOffL
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [PlayerX+1], a
	ld a, h
	ld [PlayerX], a
	xor a
	ld [PlayerXFrac], a
	ret

;Push the player out of any solid tile on his right edge
ResolvePlayerXRight:
	ld a, [PlayerY]
	bit 7, a
	ret nz							;Above the top of the screen: no tiles up there
	call CalcPlayerBox
	ld a, [PlayerColR]
	ld b, a
	ld a, [PlayerRowT]
	ld c, a
.Loop
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .Hit
	inc c
	ld a, [PlayerRowB]
	cp c
	jr nc, .Loop
	ret
.Hit
	;PlayerX = PlayerColR * 8 - (ColOffR + 1)
	ld h, 0
	ld l, b
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	sub ColOffR + 1
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [PlayerX+1], a
	ld a, h
	ld [PlayerX], a
	xor a
	ld [PlayerXFrac], a
	ret

;Vertical collision: land on floors, "bonk" on ceilings
ResolvePlayerY:
	;He may jump above the top of the screen, but only so far
	ld a, [PlayerY]
	bit 7, a
	jr z, .CheckDir
	ld a, [PlayerY+1]
	cp 256 - TopMargin
	jr nc, .AboveTop
	ld a, 256 - TopMargin
	ld [PlayerY+1], a
	ld a, $FF
	ld [PlayerY], a
	xor a
	ld [PlayerYFrac], a
	ld [PlayerVelY], a
	ld [PlayerVelY+1], a
.AboveTop
	;Past the top of the stage there is nothing to bump into
	ret
.CheckDir
	call CalcPlayerBox
	ld a, [PlayerVelY]
	bit 7, a
	jr nz, .Up
	;Falling: check the bottom edge row
	ld a, [PlayerRowB]
	ld c, a
	ld a, [PlayerColL]
	ld b, a
.LoopDown
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .Land
	inc b
	ld a, [PlayerColR]
	cp b
	jr nc, .LoopDown
	ret
.Land
	;PlayerY = PlayerRowB * 8 - (ColOffB + 1)
	ld h, 0
	ld l, c
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	sub ColOffB + 1
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	ld a, l
	ld [PlayerY+1], a
	ld a, h
	ld [PlayerY], a
	xor a
	ld [PlayerYFrac], a
	ld [PlayerVelY], a
	ld [PlayerVelY+1], a
	ld a, 1
	ld [PlayerGround], a
	ret
.Up
	;Rising: check the top edge row
	ld a, [PlayerRowT]
	ld c, a
	ld a, [PlayerColL]
	ld b, a
.LoopUp
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .Bonk
	inc b
	ld a, [PlayerColR]
	cp b
	jr nc, .LoopUp
	ret
.Bonk
	;PlayerY = (PlayerRowT + 1) * 8
	inc c
	ld h, 0
	ld l, c
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	ld [PlayerY+1], a
	ld a, h
	ld [PlayerY], a
	xor a
	ld [PlayerYFrac], a
	ld [PlayerVelY], a
	ld [PlayerVelY+1], a
	ret
	

	
;Update PlayerGround from the tile just below his feet
CheckGround:
	;Row below = (PlayerY + ColOffB + 1) >> 3
	ld a, [PlayerY+1]
	add ColOffB + 1
	ld l, a
	ld a, [PlayerY]
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld c, l
	ld a, [PlayerColL]
	ld b, a
.Loop
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .Grounded
	inc b
	ld a, [PlayerColR]
	cp b
	jr nc, .Loop
.Airborne
	xor a
	ld [PlayerGround], a
	ret
.Grounded
	ld a, 1
	ld [PlayerGround], a
	ret

;Conveyor belts: shift the player while he stands on one
ConveyorPush:
	ld a, [PlayerGround]
	or a
	ret z							;Only while standing on a belt
	call CalcPlayerBox
	;Row of the tile directly below his feet
	ld a, [PlayerY+1]
	add ColOffB + 1
	ld l, a
	ld a, [PlayerY]
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld c, l						;C = row below feet
	;Check the left column first, then the right
	ld a, [PlayerColL]
	ld b, a
	push bc
	call GetTileXY
	call GetCollType
	pop bc
	cp CollConveyorL
	jr z, .Left
	cp CollConveyorR
	jr z, .Right
	ld a, [PlayerColR]
	ld b, a
	call GetTileXY
	call GetCollType
	cp CollConveyorL
	jr z, .Left
	cp CollConveyorR
	jr z, .Right
	ret
.Left
	ld de, -ConveyorSpeed
	call MovePlayerX
	call ResolvePlayerXLeft
	call ClampPlayerX
	ret
.Right
	ld de, ConveyorSpeed
	call MovePlayerX
	call ResolvePlayerXRight
	call ClampPlayerX
	ret

;Deadly tiles take every heart at once
CheckLethal:
	ld a, [PlayerY]
	bit 7, a
	ret nz							;Nothing up there is deadly
	call CalcPlayerBox
	ld a, [PlayerRowT]
	ld c, a
.Row
	ld a, [PlayerColL]
	ld b, a
.Col
	push bc
	call GetTileXY
	call GetCollType
	pop bc
	cp CollDeadly
	jr z, .Lethal
	inc b
	ld a, [PlayerColR]
	cp b
	jr nc, .Col
	inc c
	ld a, [PlayerRowB]
	cp c
	jr nc, .Row
	ret
.Lethal
	jp PlayerDie

;Lose a heart.  Out of hearts, he dies.
PlayerHurt:
	ld a, [PlayerState]
	or a
	ret nz
	ld a, [InvulnTimer]
	or a
	ret nz
	ld a, [Hearts]
	or a
	jr z, .Die
	dec a
	ld [Hearts], a
	jr z, .Die
	ld a, HurtFrames
	ld [InvulnTimer], a
.HitSound					;Play hit sound
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_HBJ_HIT
	call AudioROM+$24
	pop bc
	pop de
	ret
.Die
	jp PlayerDie

;Out of hearts: the Mario death.  He hops up, then falls through the stage.
PlayerDie:
	xor a
	ld [Hearts], a
	ld [InvulnTimer], a
	ld [ShootTimer], a
	ld [PlayerGround], a
	inc a
	ld [PlayerState], a			;PSTATE_DEAD
	ld a, HIGH(DeathJumpSpeed)
	ld [PlayerVelY], a
	ld a, LOW(DeathJumpSpeed)
	ld [PlayerVelY+1], a
.HitSound						;Play hit sound
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_HBJ_HIT
	call AudioROM+$24
	pop bc
	pop de
	ret

;Death fall: no tile collision, so he drops straight through the floor
UpdateDeath:
	ld a, [PlayerVelY+1]
	add LOW(Gravity)
	ld [PlayerVelY+1], a
	ld a, [PlayerVelY]
	adc HIGH(Gravity)
	ld [PlayerVelY], a
	;Clamp the fall
	bit 7, a
	jr nz, .Move
	ld a, [PlayerVelY]
	cp HIGH(MaxFallSpeed)
	jr c, .Move
	jr nz, .Clamp
	ld a, [PlayerVelY+1]
	cp LOW(MaxFallSpeed)
	jr c, .Move
	jr z, .Move
.Clamp
	ld a, HIGH(MaxFallSpeed)
	ld [PlayerVelY], a
	ld a, LOW(MaxFallSpeed)
	ld [PlayerVelY+1], a
.Move
	ld a, [PlayerVelY]
	ld d, a
	ld a, [PlayerVelY+1]
	ld e, a
	call MovePlayerY
	ld a, [PlayerY]
	bit 7, a
	ret nz							;Still on the way up above the stage
	or a
	jr nz, .Gone
	ld a, [PlayerY+1]
	cp 200
	ret c
.Gone
	add sp, 2
	jp PlayerLose

;Start toggles the pause, freezing everything until it is pressed again
CheckPause:
	ld a, [PlayerState]
	or a
	ret nz
	ld a, [CurInputB]
	and JOYP_START
	jr z, .Released
	ld a, [StartPrev]
	or a
	ret nz
	ld a, 1
	ld [StartPrev], a
	jp PauseSound
.Released
	xor a
	ld [StartPrev], a
	ret
	
PauseSound:										;Play pause sound
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_PERSONAL_BEST
	call AudioROM+$24
	pop bc
	pop de

PauseLoop:
.Paused
	call PauseFrame
	call ReadPadButtons
	ld a, [CurInputB]
	and JOYP_START
	jr nz, .Paused				;Still held: stay paused
.WaitPress
	call PauseFrame
	call ReadPadButtons
	ld a, [CurInputB]
	and JOYP_START
	jr z, .WaitPress
	ld a, 1
	ld [StartPrev], a			;Swallow this press
	ret

PauseFrame:
	call AudioFrame
	call WaitFrameTick
	ld a, HIGH(OAMRAM)
	call hOAMDMA
	ret

;Restart the stage if he fell out of the bottom
CheckFall:
	ld a, [PlayerState]
	or a
	ret nz							;The death fall is handled by UpdateDeath
	ld a, [PlayerY]
	bit 7, a
	ret nz							;Above the top of the stage, not below it
	or a
	jr nz, .Fell					;High byte set: well below the stage
	ld a, [PlayerY+1]
	cp 144
	ret c							;Still inside
.Fell
	add sp, 2						;Drop CheckFall's return address
;	ld a, [LevelNum]
;	or a
;	jp z, Level11
;	cp 1
;	jp z, Level12
;	cp 2
;	jp z, Level13
;	cp 3
;	jp z, Level21
;	cp 4
;	jp z, Level22
;	cp 5
;	jp z, Level31
;	cp 6
;	jp z, Level32
	jp PlayerLose

;Advance to the next level when he touches the right edge
CheckLevelExit:
	ld a, [PlayerState]
	or a
	ret nz							;He is dying: the exit can wait
	;Compare PlayerX with PlayerMaxX
	ld a, [PlayerMaxX+1]
	ld h, a
	ld a, [PlayerMaxX]
	ld l, a
	ld a, [PlayerX]
	cp h
	ret c							;PlayerX < PlayerMaxX
	jr nz, .Exit
	ld a, [PlayerX+1]
	cp l
	ret c
.Exit
	add sp, 2						;Drop CheckLevelExit's return address
	ld a, [LevelNum]
	or a
	jp z, Level12					;Level 1-1 -> 1-2
	cp 1
	jp z, Level21					;Level 1-2 -> 2-1
	cp 2
	jp z, Level21					;Level 1-3 -> 2-1
	cp 3
	jp z, Level22					;Level 2-1 -> 2-2
	cp 4
	jp z, Level31					;Level 2-2 -> 3-1
	cp 5
	jp z, Level32					;Level 3-1 -> 3-2
	jp EndScreen					;Finished level 3-2

;Face the sprite left/right (X flip)
FaceLeft:
	ld a, [HBJOAM+7]
	or %11110000
	ld [HBJOAM+7], a
	ret

FaceRight:
	ld a, [HBJOAM+7]
	and %00001111
	ld [HBJOAM+7], a
	ret

;Camera follows the player, keeping him 64 px from the left edge.
;Clamped so the camera never scrolls past the level edges.
FollowPlayer:
	ld a, [PlayerX+1]
	sub 64
	ld e, a
	ld a, [PlayerX]
	sbc 0
	ld d, a
	jr c, .Zero						;Player near the left edge: camera stays at 0
	ld a, [CameraMaxX+1]
	ld h, a
	ld a, [CameraMaxX]
	ld l, a
	ld a, d
	cp h
	jr c, .Store
	jr nz, .Max
	ld a, e
	cp l
	jr c, .Store
	jr z, .Store
.Max
	ld d, h
	ld e, l
	jr .Store
.Zero
	ld de, 0
.Store
	ld a, e
	ld [CameraX], a
	ld a, d
	ld [CameraX+1], a
	ret
	
;Player sprite X/Y = world position - camera position
UpdatePlayerSprite:
	ld a, [PlayerX+1]
	ld e, a
	ld a, [PlayerX]
	ld d, a							;DE = world X
	ld a, [CameraX]
	ld l, a
	ld a, [CameraX+1]
	ld h, a							;HL = camera X
	ld a, e
	sub l
	ld e, a
	ld a, d
	sbc h
	ld d, a							;DE = screen X
	ld a, d
	or a
	jr nz, .hide					;Negative or off the right side
	ld a, e
	cp 160
	jr nc, .hide
	ld a, e
	ld [HBJOAM+3], a				;Sprite X (screen space)
	ld a, [PlayerY+1]
	add 16							;OAM Y = screen Y + 16
	ld [HBJOAM+4], a
	ret
.hide
	ld a, 160						;OAM X >= 168 is off screen
	ld [HBJOAM+3], a
	ret

;Buffer the level column that just came into view.
;Player speed is < 8 px/frame, so at most one column is needed per frame.
QueueColumns:
	;C = newTile = CameraX >> 3
	ld a, [CameraX+1]
	ld b, a
	ld a, [CameraX]
	srl b
	rra
	srl b
	rra
	srl b
	rra
	ld c, a
	ld a, [CameraTile]
	cp c
	ret z							;Still in the same tile column
	jr c, .MovedRight
	;Moved left: incoming column is the new leftmost one
	ld a, c
	ld [CameraTile], a
	ld d, a
	jp DrawColumnToBuf
.MovedRight
	;Moved right: incoming column is 20 past the new leftmost one
	;(the right edge can show a sliver of a 21st column)
	ld a, c
	ld [CameraTile], a
	add 20
	ld d, a
	jp DrawColumnToBuf
	
InitObjSprites:						;Initialize "object sprites" (aka "metasprites")
	ld hl, ObjRAM
	
	;Object 1: Hamburger Jones
	xor a
	ld [hli], a						;Starting OAM entry
	ld a, 3
	ld [hli], a						;Object width
	ld a, 3
	ld [hli], a						;Object height
	ld a, [PlayerX]
	ld [hli], a						;Object X position
	ld a, [PlayerY]
	ld [hli], a						;Object Y position
	xor a
	ld [hli], a						;Current frame
	ld [hli], a						;Object ID
;	ld a, %00001111
	ld [hli], a						;X/Y flip
	
	ld a, $FF						;End of objects
	ld [hl], a
	ret
	
;**********************************************************************************************
;* Object system                                                                               *
;**********************************************************************************************

;Build a table of row start pointers so tile lookups do not multiply every call.
BuildRowPtrs:
	ld hl, LevelBuf
	ld de, RowPtrs
	ld b, 18
.row
	ld a, l
	ld [de], a
	inc de
	ld a, h
	ld [de], a
	inc de
	push de
	ld a, [LevelW]
	ld e, a
	ld d, 0
	add hl, de
	pop de
	dec b
	jr nz, .row
	ret

;Mark every object slot as free.
InitObjects:
	ld hl, Objects
	ld b, OBJ_COUNT
	ld a, OBJ_NONE
.loop
	ld [hl], a
	push bc
	ld bc, O_SIZE
	add hl, bc
	pop bc
	dec b
	jr nz, .loop
	ret

;Find a free object slot.  Returns DE = slot, or carry set if full.
FindFreeObjSlot:
	ld de, Objects
	ld b, OBJ_COUNT
.loop
	ld a, [de]
	cp OBJ_NONE
	ret z
	ld a, e
	add O_SIZE
	ld e, a
	jr nc, .noInc
	inc d
.noInc
	dec b
	jr nz, .loop
	scf
	ret

;A = object type -> HL = ObjTypeTable entry (preserves DE and BC).
;Entries are 9 bytes, so HL = type * 9 + ObjTypeTable.
GetObjEntry:
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	push de
	ld e, a
	ld d, 0
	add hl, de
	pop de
	ld a, l
	add LOW(ObjTypeTable)
	ld l, a
	ld a, h
	adc HIGH(ObjTypeTable)
	ld h, a
	ret

;Read LevelNum and point the record scanner at that level's object list.
;Nothing is placed in a slot here: StreamAllObjects fills the screen the level
;opens on, and StreamObjects keeps topping the slots up as the camera moves,
;so a level may list as many objects as it likes.
SpawnLevelObjects:
	ld a, [LevelNum]
	add a
	ld l, a
	ld h, 0
	ld de, LevelObjTable
	add hl, de
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ld a, l
	ld [ObjListBase], a
	ld [ObjListPtr], a
	ld a, h
	ld [ObjListBase + 1], a
	ld [ObjListPtr + 1], a
	xor a
	ld [ObjRecIdx], a
	;Forget anything collected or killed in an earlier run of this level
	ld hl, ObjSpentMap
	ld b, OBJ_REC_MAX / 8
	xor a
.clearSpent
	ld [hli], a
	dec b
	jr nz, .clearSpent
	;Count the records, so a full pass knows how many there are
	ld a, [ObjListBase]
	ld l, a
	ld a, [ObjListBase + 1]
	ld h, a
	xor a
	ld c, a					;C = record count
.count
	ld a, [hli]
	cp $FF
	jr z, .counted
	inc c
	inc hl
	inc hl
	inc hl
	jr .count
.counted
	ld a, c
	ld [ObjRecCount], a
	call StreamAllObjects
	ret

;Examine every placement record once.  Used at level load, so the opening
;screen is populated before the first frame is drawn.
StreamAllObjects:
	ld a, [ObjRecCount]
	or a
	ret z
	ld b, a
.loop
	push bc
	call SpawnRecord
	pop bc
	dec b
	jr nz, .loop
	ret

;Examine OBJ_SCAN_PER_FRAME records.  Called once per frame from UpdateObjects.
StreamObjects:
	ld a, [ObjRecCount]
	or a
	ret z
	ld b, OBJ_SCAN_PER_FRAME
.loop
	push bc
	call SpawnRecord
	pop bc
	dec b
	jr nz, .loop
	ret

;Take the record the scanner is sitting on and give it a slot if it has come
;near the camera, no slot already holds it, and it has not been collected or
;killed.  The scanner steps one record per call and wraps at the $FF
;terminator, so a record that could not be spawned because every slot was
;busy simply gets another try on the next pass.
SpawnRecord:
	ld a, [ObjListPtr]
	ld l, a
	ld a, [ObjListPtr + 1]
	ld h, a
.read
	ld a, [hli]					;Type
	cp $FF
	jr nz, .haveRecord
	;Back to the first record of the list
	ld a, [ObjListBase]
	ld [ObjListPtr], a
	ld l, a
	ld a, [ObjListBase + 1]
	ld [ObjListPtr + 1], a
	ld h, a
	xor a
	ld [ObjRecIdx], a
	jr .read
.haveRecord
	ld [ObjSpawnType], a
	ld a, [hli]
	ld [ObjSpawnX], a				;x tile
	ld a, [hli]
	ld [ObjSpawnY], a				;y tile (floor row)
	ld a, [hli]
	ld [ObjSpawnFlags], a
	;Step the scanner on first, so none of the exits below can wedge it
	ld a, l
	ld [ObjListPtr], a
	ld a, h
	ld [ObjListPtr + 1], a
	ld a, [ObjRecIdx]
	ld [ObjSpawnRec], a
	inc a
	ld [ObjRecIdx], a
	;Not near the camera yet?  Leave it for a later pass
	ld a, [ObjSpawnX]
	call RecordNearCamera
	ret nc
	;Already collected or killed?
	ld a, [ObjSpawnRec]
	call ObjRecordSpent
	ret c
	;A slot may already be holding it from an earlier pass
	ld a, [ObjSpawnRec]
	call ObjRecordLive
	ret c
	ld a, [ObjSpawnX]
	ld b, a
	ld a, [ObjSpawnType]
	call SpawnObjectRecord
	ret

;A = x tile.  Carry set if that record is inside the streaming window.
RecordNearCamera:
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl					;Tiles to pixels
	call ObjXInWindow
	ret

;HL = an X position in pixels.  Carry set if it is inside the window that
;stays live around the camera: OBJ_WINDOW_BACK pixels behind the left edge to
;OBJ_WINDOW_AHEAD pixels past it.  Both sides are compared as signed 16-bit
;values, so positions left of 0 work as well.
ObjXInWindow:
	push bc
	ld a, [CameraX]
	ld c, a
	ld a, [CameraX + 1]
	ld b, a
	ld a, l
	sub c
	ld l, a
	ld a, h
	sbc b
	ld h, a					;HL = position - camera
	bit 7, h
	jr nz, .behind
	ld a, h
	or a
	jr nz, .out				;More than 256 px to the right
	ld a, l
	cp OBJ_WINDOW_AHEAD
	jr nc, .out
	scf
	jr .done
.behind
	ld a, h
	cp $FF
	jr nz, .out				;More than 256 px to the left
	ld a, l
	cp 256 - OBJ_WINDOW_BACK
	jr c, .out
	scf
	jr .done
.out
	and a
.done
	pop bc
	ret

;A = placement record index.  Carry set if a live slot is already using it.
ObjRecordLive:
	ld c, a					;C = record index
	ld de, Objects
	ld b, OBJ_COUNT
.loop
	ld a, [de]		;de + O_TYPE
	cp OBJ_NONE
	jr z, .next
	push hl
	ld hl, O_REC
	add hl, de
	ld a, [hl]		;de + O_REC
	pop hl
	cp c
	jr z, .live
.next
	ld a, e
	add O_SIZE
	ld e, a
	jr nc, .noInc
	inc d
.noInc
	dec b
	jr nz, .loop
	and a
	ret
.live
	scf
	ret

;A = placement record index -> HL = the byte holding its bit, C = the bit.
;Preserves DE.
ObjRecordBit:
	ld c, a
	and %00000111
	ld b, a
	ld a, c
	srl a
	srl a
	srl a
	push de
	ld e, a
	ld d, 0
	ld hl, ObjSpentMap
	add hl, de
	pop de
	ld a, %00000001
	inc b
.shift
	dec b
	jr z, .done
	add a
	jr .shift
.done
	ld c, a
	ret

;A = placement record index.  Carry set if it has been collected or killed.
ObjRecordSpent:
	call ObjRecordBit
	ld a, [hl]
	and c
	jr z, .no
	scf
	ret
.no
	and a
	ret

;A = placement record index.  Remember that it must not come back.
ObjMarkSpent:
	call ObjRecordBit
	ld a, [hl]
	or c
	ld [hl], a
	ret

;A = type, B = x tile.  ObjSpawnY, ObjSpawnFlags and ObjSpawnRec must be set.
;Fills the first free slot.  Carry set if every slot is taken.
SpawnObjectRecord:
	ld c, a					;C = type
	push bc						;Save type/x
	call FindFreeObjSlot
	pop bc
	jp c, .full

		;Initialise the slot
	ld a, c
	ld [de], a		;de + O_TYPE

	;Flags: the bosses carry their hit points in the low three bits
	ld a, c
	cp OBJ_ORANGE
	jr z, .bossHP
	cp OBJ_BANANA
	jr z, .bossHP
	cp OBJ_TOMATO
	jr z, .bossHP
	xor a
	jr .storeFlags
.bossHP
	ld a, BossHP
.storeFlags
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	xor a							;Everything else starts at zero
	push hl
	ld hl, O_XF
	add hl, de
	ld [hl], a		;de + O_XF
	pop hl
	push hl
	ld hl, O_YF
	add hl, de
	ld [hl], a		;de + O_YF
	pop hl
	push hl
	ld hl, O_FRAME
	add hl, de
	ld [hl], a		;de + O_FRAME
	pop hl
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	push hl
	ld hl, O_EXTRA
	add hl, de
	ld [hl], a		;de + O_EXTRA
	pop hl
	push hl
	ld hl, O_VX
	add hl, de
	ld [hl], a		;de + O_VX
	pop hl
	push hl
	ld hl, O_VX + 1
	add hl, de
	ld [hl], a		;de + O_VX + 1
	pop hl
	push hl
	ld hl, O_VY
	add hl, de
	ld [hl], a		;de + O_VY
	pop hl
	push hl
	ld hl, O_VY + 1
	add hl, de
	ld [hl], a		;de + O_VY + 1
	pop hl
	ld a, [ObjSpawnRec]
	push hl
	ld hl, O_REC
	add hl, de
	ld [hl], a		;de + O_REC
	pop hl

	;X = xTile * 8
	ld h, 0
	ld l, b
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, l
	inc de
	inc de
	inc de
	ld [de], a		;de + O_X + 1
	dec de
	dec de
	dec de
	ld a, h
	inc de
	inc de
	ld [de], a		;de + O_X
	dec de
	dec de

	;Look up type data: height, speed, behavior
	ld a, c
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_H
	pop hl
	ld [ObjH], a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_SPEED
	pop hl
	ld [ObjSpeedTmp], a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_BEHAV
	pop hl
	ld [ObjBehavTmp], a

	;Y = yTile * 8 - height * 8  (yTile is the floor row)
	ld a, [ObjSpawnY]
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld a, [ObjH]
	add a
	add a
	add a
	ld c, a
	ld a, l
	sub c
	ld l, a
	ld a, h
	sbc 0
	ld h, a
	bit 7, h
	jr z, .yOk
	ld hl, 0
.yOk
	ld a, l
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld [hl], a		;de + O_Y + 1
	pop hl
	ld a, h
	push hl
	ld hl, O_Y
	add hl, de
	ld [hl], a		;de + O_Y
	pop hl

	;Choose direction and velocity
	ld a, [ObjSpawnFlags]
	and PF_NEG
	jr z, .positive
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	or OF_FACELEFT
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	ld a, [ObjSpeedTmp]
	cpl
	add 1
	ld c, a
	ld a, $FF
	ld b, a
	jr .setVel
.positive
	ld a, [ObjSpeedTmp]
	ld c, a
	xor a
	ld b, a
.setVel
	ld a, [ObjBehavTmp]
	and %00001111
	cp OBJ_B_WORM
	jr z, .vertical
	cp OBJ_B_PLATFORM
	jr nz, .horizontal
.vertical
	;Worms and arrow platforms move vertically
	ld a, c
	push hl
	ld hl, O_VY + 1
	add hl, de
	ld [hl], a		;de + O_VY + 1
	pop hl
	ld a, b
	push hl
	ld hl, O_VY
	add hl, de
	ld [hl], a		;de + O_VY
	pop hl
	jr .spawned
.horizontal
	ld a, c
	push hl
	ld hl, O_VX + 1
	add hl, de
	ld [hl], a		;de + O_VX + 1
	pop hl
	ld a, b
	push hl
	ld hl, O_VX
	add hl, de
	ld [hl], a		;de + O_VX
	pop hl
.spawned
	;Fill in the first patrol leg
	call ResetObjPatrol
	and a
	ret
.full
	scf
	ret

;Call once per frame, after the player has moved.
UpdateObjects:
	call CalcPlayerBox				;Player box: computed once, reused by every object
	ld de, Objects
	ld b, OBJ_COUNT
.loop
	ld a, [de]		;de + O_TYPE
	cp OBJ_NONE
	jr z, .next
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	bit 6, a
	jr nz, .dying
	;Hand the slot back once the object has left the streaming window.  It is
	;off screen by then and its placement record is still in the level's list,
	;so the streamer brings it back if the camera returns.
	call ObjOutsideWindow
	jr c, .release
	;Skip objects more than 32 px outside the 160 px view.  They keep
	;their state and carry on from there when they scroll back in.
	call ObjNearCamera
	jr nc, .next
	push bc						;B is the slot counter
	call UpdateObject
	pop bc
	jr .next
.release
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	jr .next
.dying
	push bc
	call UpdateDyingObject
	pop bc
.next
	ld a, e
	add O_SIZE
	ld e, a
	jr nc, .noInc
	inc d
.noInc
	dec b
	jr nz, .loop
	;Then look at a few placement records, refilling the slots that were just
	;freed (or freed by a collected item) with whatever is entering the view.
	call StreamObjects
	ret

;Carry set if the object has left the streaming window and should give its
;slot back.  DE = object.
ObjOutsideWindow:
	inc de
	inc de
	ld a, [de]		;de + O_X
	ld h, a
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld l, a
	call ObjXInWindow
	ccf
	ret

;Carry set if the object is close enough to the camera to need updating.
;CameraX is low byte first and an object's X may be negative, so the
;difference is compared as a signed 16-bit value.
ObjNearCamera:
	push bc
	inc de
	inc de
	ld a, [de]		;de + O_X
	dec de
	dec de
	ld h, a							;H = object X (high)
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld l, a							;L = object X (low)
	ld a, [CameraX]
	ld c, a
	ld a, [CameraX + 1]
	ld b, a							;BC = camera X
	ld a, l
	sub c
	ld l, a							;L = dx low
	ld a, h
	sbc b							;A = dx high
	or a
	jr nz, .negative
	ld a, l
	cp 192							;0..191: on screen or just past its edges
	jr nc, .far
	scf
	jr .out
.negative
	cp $FF
	jr nz, .far					;More than 256 px to the left
	ld a, l
	cp $E0						;-$20 = 32 px of slack
	jr c, .far
	scf
	jr .out
.far
	and a
.out
	pop bc
	ret

;Animate, move, then test against the player.
UpdateObject:
	;Explosions only animate: no movement and no player collision
	ld a, [de]		;de + O_TYPE
	cp OBJ_EXPLODE
	jp z, UpdateExplodeObj
	;A boss that was just hit flashes its dead frame and cannot be hurt
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	bit 5, a
	jp nz, UpdateBossInvuln
	;Read this object's type data once; everything below reuses it.
	ld a, [de]		;de + O_TYPE
	call GetObjEntry
	push hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_W
	pop hl
	ld [ObjW], a
	push hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_H
	pop hl
	ld [ObjH], a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_BEHAV
	pop hl
	ld [ObjBehavTmp], a

	push hl
	ld hl, O_TIMER
	add hl, de
	ld a, [hl]		;de + O_TIMER
	pop hl
	or a
	jr z, .newFrame
	dec a
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	jr .behavior
.newFrame
	ld a, OBJ_ANIM_DELAY
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	ld a, [de]		;de + O_TYPE
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_ANIM
	pop hl
	ld c, a
	or a
	jr z, .behavior
	push hl
	ld hl, O_FRAME
	add hl, de
	ld a, [hl]		;de + O_FRAME
	pop hl
	inc a
	cp c
	jr c, .storeFrame
	xor a
.storeFrame
	push hl
	ld hl, O_FRAME
	add hl, de
	ld [hl], a		;de + O_FRAME
	pop hl
.behavior
	ld a, [ObjBehavTmp]				;Cached at the top of this routine
	and %00001111
	cp OBJ_B_WALK
	jr z, .horiz
	cp OBJ_B_SWIM
	jr z, .horiz
	cp OBJ_B_PLATFORM
	jr z, .platform
	cp OBJ_B_LASER
	jr z, .laser
	cp OBJ_B_WORM
	jr nz, .static
	call UpdateWormObj
	jr .checkPlayer
.horiz
	;Walkers and swimmers both patrol horizontally
	call UpdateWalkObj
	jr .checkPlayer
.platform
	jp UpdatePlatformObj
.laser
	jp UpdateShotObj
.static
	call CalcObjBox					;Items do not move, but still need a box
.checkPlayer
	call CheckObjPlayer
	ret

UpdateDyingObject:
	push hl
	ld hl, O_TIMER
	add hl, de
	ld a, [hl]		;de + O_TIMER
	pop hl
	or a
	jr z, .remove
	dec a
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	ret
.remove
	;It died, so its placement record must not spawn it again
	push hl
	ld hl, O_REC
	add hl, de
	ld a, [hl]		;de + O_REC
	pop hl
	call ObjMarkSpent
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	ret

;DE = object.  Hook for projectile collision later.
DestroyObject:
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	or OF_DYING
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	ld a, OBJ_DEATH_DELAY
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	xor a
	push hl
	ld hl, O_VX
	add hl, de
	ld [hl], a		;de + O_VX
	pop hl
	push hl
	ld hl, O_VX + 1
	add hl, de
	ld [hl], a		;de + O_VX + 1
	pop hl
	push hl
	ld hl, O_VY
	add hl, de
	ld [hl], a		;de + O_VY
	pop hl
	push hl
	ld hl, O_VY + 1
	add hl, de
	ld [hl], a		;de + O_VY + 1
	pop hl
	ld a, [de]		;de + O_TYPE
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_DEAD
	pop hl
	push hl
	ld h, d
	ld l, e
	set 2, l
	set 3, l
	ld [hl], a		;de + O_FRAME
	pop hl
	ret

;An arrow platform bobs up and down its patrol leg.  ResolvePlayerPlatforms
;is what makes it solid to the player.
UpdatePlatformObj:
	call ObjPatrolY
	call MoveObjY
	call ClampObjY
	ret

;Boss between hits: hold the dead frame, then recover
UpdateBossInvuln:
	push hl
	ld hl, O_TIMER
	add hl, de
	ld a, [hl]		;de + O_TIMER
	pop hl
	or a
	jr z, .Recover
	dec a
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	ret
.Recover
	inc de
	ld a, [de]		;de + O_FLAGS
	and %11011111				;Clear OF_INVULN
	ld [de], a		;de + O_FLAGS
	dec de
	xor a
	push hl
	ld hl, O_FRAME
	add hl, de
	ld [hl], a		;de + O_FRAME
	pop hl
	ret

;Explosion: three quick frames, then the slot goes back to the pool
UpdateExplodeObj:
	push hl
	ld hl, O_TIMER
	add hl, de
	ld a, [hl]		;de + O_TIMER
	pop hl
	or a
	jr z, .NextFrame
	dec a
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
	ret
.NextFrame
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], 5
	pop hl
	push hl
	ld hl, O_FRAME
	add hl, de
	ld a, [hl]		;de + O_FRAME
	inc a
	cp 3
	jr nc, .Finished
	ld [hl], a		;de + O_FRAME
	pop hl
	ret
.Finished
	pop hl
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	ret

;Laser projectile: fly forward and break on the first solid tile or enemy
UpdateShotObj:
	push bc
	push de
	call MoveObjX
	call ObjOnScreen				;Also covers the streaming window
	jr c, .OnScreen
	;Off the visible screen: nothing left to hit, so drop it at once and
	;save the per-frame collision work
	call ShotRemove
	pop de
	pop bc
	ret
.OnScreen
	;Tile under the projectile
	ld h, d
	ld l, e
	set 1, l
	set 0, l		;de + O_X + 1
	ld a, [hl]
	ld c, a
	ld [ShotXL], a				;Keep his pixel X for the hit test
	res 0, l		;de + O_X
	ld a, [hl]
	add a
	add a
	add a
	add a
	add a					;High byte * 32
	ld b, a
	ld a, c
	srl a
	srl a
	srl a
	or b
	ld b, a					;B = tile column
	ld [ShotCol], a
	ld h, d
	ld l, e
	set 1, l
	set 2, l		;de + O_Y + 1
	ld a, [hl]
	srl a
	srl a
	srl a
	ld c, a					;C = tile row
	ld [ShotRow], a
	call GetTileXY
	call IsTileSolid
	jr c, .Remove
	;Only look for a target when the projectile reaches a new tile column: the
	;answer cannot change inside the one it is already in
	ld a, [ShotCol]
	ld b, a
	ld a, [ShotColPrev]
	cp b
	jr z, .Done
	ld a, b
	ld [ShotColPrev], a
	call ShotHitObject
	jr c, .Remove
.Done
	pop de
	pop bc
	ret
.Remove
	call ShotRemove
	pop de
	pop bc
	ret

;DE = a projectile that is done: hand its slot straight back
;Carry set if the projectile hit an enemy (which then takes the damage)
ShotHitObject:
	push bc
	push de
	ld de, Objects
	ld b, OBJ_COUNT
.Loop
	ld a, [de]		;de + O_TYPE
	cp OBJ_NONE
	jr z, .Next
	cp OBJ_LASER_SHOT
	jr z, .Next
	cp OBJ_EXPLODE
	jr z, .Next
	;Cheap reject: anything more than 40 px away in X cannot be hit, so
	;skip the type lookup and box maths for it
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld l, a
	ld a, [ShotXL]
	ld h, a
	ld a, l
	sub h
	add 40
	cp 81
	jr nc, .Next
	ld a, [de]		;de + O_TYPE (the reject above used A)
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_BEHAV
	pop hl
	and OTF_HAZARD
	jr z, .Next				;Items and platforms are safe to shoot through
	push hl
	inc hl
	inc hl
	ld a, [hli]		;hl + OT_W
	ld [ObjW], a
	ld a, [hl]		;hl + OT_H
	ld [ObjH], a
	pop hl
	call CalcObjBox
	;Is the projectile's tile inside the object's box?
	ld a, [ShotCol]
	ld c, a
	ld a, [ObjColR]
	cp c
	jr c, .Next
	ld a, [ObjColL]
	cp c
	jr c, .Rows
	jr z, .Rows
	jr .Next
.Rows
	ld a, [ShotRow]
	ld c, a
	ld a, [ObjRowB]
	cp c
	jr c, .Next
	ld a, [ObjRowT]
	cp c
	jr c, .Hit
	jr z, .Hit
	jr .Next
.Hit
	call DamageObject
	pop de
	pop bc
	scf
	ret
.Next
	ld a, e
	add O_SIZE
	ld e, a
	jr nc, .NoCarry
	inc d
.NoCarry
	dec b
	jr nz, .Loop
	pop de
	pop bc
	and a
	ret

;DE = enemy.  Bosses take five hits; everything else dies at once.
DamageObject:
	push bc
	push hl
	ld a, [de]		;de + O_TYPE
	cp OBJ_ORANGE
	jr z, .Boss
	cp OBJ_BANANA
	jr z, .Boss
	cp OBJ_TOMATO
	jr z, .Boss
.NotBoss
	pop hl
	pop bc
	jp KillObject
.Boss
	ld h, d
	ld l, e
	set 0, l		;de + O_FLAGS
	ld a, [hl]
	and OF_INVULN
	jr nz, .Done				;Still flashing: no damage
	ld a, [hl]
	and OF_HP_MASK
	dec a
	jr z, .Defeated
	;Keep the new hit count and start the flash
	ld b, a
	ld a, [hl]
	and %11111000
	or b
	or OF_INVULN
	ld [hl], a		;de + O_FLAGS
	call SetObjDeadFrame
	ld a, BossInvulnFrames
	push hl
	ld hl, O_TIMER
	add hl, de
	ld [hl], a		;de + O_TIMER
	pop hl
.Done
	pop hl
	pop bc
	call EnemyHitSound
	ret
.Defeated
	pop hl
	pop bc
	jp KillObject

;DE = object.  Show the frame its type uses for dying
SetObjDeadFrame:
	push hl
	ld a, [de]		;de + O_TYPE
	call GetObjEntry
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_DEAD
	pop hl
	push hl
	ld h, d
	ld l, e
	set 2, l
	set 3, l		;de + O_FRAME
	ld [hl], a
	pop hl
	ret

EnemyHitSound:									;Play enemy hit sound						
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_KILL_ENEMY
	call AudioROM+$24
	pop bc
	pop de
	ret

;DE = enemy.  Free its slot, forget its record and leave an explosion behind.
KillObject:
	push bc
	push de
	ld h, d
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	set 3, l		;de + O_REC
	ld a, [hl]
	cp $FF
	jr z, .NoRecord
	call ObjMarkSpent
.NoRecord
	call ExplosionSound
	pop de
	push de
	call SpawnExplosion
	pop de
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	pop bc
	ret
	
ExplosionSound:									;Play explosion sound						
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_EXPLODE
	call AudioROM+$24
	pop bc
	pop de
	ret

;DE = something that just blew up.  Drop a 2x2 explosion on it.
SpawnExplosion:
	push bc
	push de
	;Remember where it happened
	inc de
	inc de
	ld a, [de]		;de + O_X
	ld [BoomX], a
	inc de
	ld a, [de]		;de + O_X + 1
	ld [BoomX + 1], a
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_Y + 1
	ld [BoomY], a
	pop de
	push de
	call FindFreeObjSlot
	jr c, .Full
	ld a, OBJ_EXPLODE
	ld [de], a		;de + O_TYPE
	xor a
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	push hl
	ld h, d
	ld l, e
	set 1, l		;de + O_X
	ld a, [BoomX]
	ld [hl], a
	set 0, l		;de + O_X + 1
	ld a, [BoomX + 1]
	ld [hl], a
	ld l, e
	set 2, l		;de + O_XF
	xor a
	ld [hl], a
	ld l, e
	set 0, l
	set 2, l		;de + O_Y
	ld [hl], a
	ld l, e
	set 1, l
	set 2, l		;de + O_Y + 1
	ld a, [BoomY]
	ld [hl], a
	ld l, e
	set 0, l
	set 1, l
	set 2, l		;de + O_YF
	xor a
	ld [hl], a
	ld l, e
	set 2, l
	set 3, l		;de + O_FRAME
	ld [hl], a
	ld l, e
	set 1, l
	set 2, l
	set 3, l		;de + O_EXTRA
	ld [hl], a
	ld l, e
	set 0, l
	set 2, l
	set 3, l		;de + O_TIMER
	ld a, 5
	ld [hl], a
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	set 3, l		;de + O_REC
	ld a, $FF
	ld [hl], a
	pop hl
.Full
	pop de
	pop bc
	ret

;Horizontal walkers and swimmers: they cover one patrol leg, then turn.
;Only a wall can make them turn any earlier.
UpdateWalkObj:
	call ObjPatrolX
	call MoveObjX
	call CalcObjBox					;Box for the position after moving
	call ObjBoxSolid
	ret nc
	call ReverseObjX
	jp ResetObjPatrol

;Vertical worms: the same idea, up and down.
UpdateWormObj:
	call ObjPatrolY
	call MoveObjY
	call CalcObjBox					;Box for the position after moving
	call ObjBoxSolid
	jr nc, .clamp
	call ReverseObjY
	call ResetObjPatrol
.clamp
	call ClampObjY
	ret

;O_EXTRA counts the pixels left in the current patrol leg.  DecObjPatrol
;takes one off every time the object crosses a pixel, so every leg covers
;exactly OT_RANGE tiles before the object turns around.
ObjPatrolX:
	push hl
	ld hl, O_EXTRA
	add hl, de
	ld a, [hl]		;de + O_EXTRA
	pop hl
	or a
	ret nz
	call ReverseObjX
	jp ResetObjPatrol

ObjPatrolY:
	push hl
	ld hl, O_EXTRA
	add hl, de
	ld a, [hl]		;de + O_EXTRA
	pop hl
	or a
	ret nz
	call ReverseObjY
	jp ResetObjPatrol

;O_EXTRA = this object type's patrol leg, in pixels.
ResetObjPatrol:
	ld a, [de]		;de + O_TYPE
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_RANGE
	pop hl
	add a
	add a
	add a						;Tiles to pixels
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 2, l
	set 3, l
	ld [hl], a		;de + O_EXTRA
	pop hl
	ret

;One more pixel of the leg has been covered.
DecObjPatrol:
	push hl
	ld hl, O_EXTRA
	add hl, de
	ld a, [hl]		;de + O_EXTRA
	pop hl
	dec a
	push hl
	ld hl, O_EXTRA
	add hl, de
	ld [hl], a		;de + O_EXTRA
	pop hl
	ret

;Add VX to the 24-bit world X position.  Object speeds are below one pixel
;per frame, so the carry out of the fraction part (or, for a leftward VX,
;the frame without one) is exactly one pixel of travel: DecObjPatrol counts
;those, which is what makes a patrol leg a fixed distance.
MoveObjX:
	push hl
	ld hl, O_XF
	add hl, de
	ld a, [hl]		;de + O_XF
	pop hl
	ld c, a
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld b, a
	inc de
	inc de
	ld a, [de]		;de + O_X
	dec de
	dec de
	ld l, a
	push hl
	ld hl, O_VX + 1
	add hl, de
	ld a, [hl]		;de + O_VX + 1
	pop hl
	add c
	ld c, a
	push af						;Keep the carry for the integer add
	jr nc, .noFracCarry
	push hl
	ld hl, O_VX
	add hl, de
	ld a, [hl]		;de + O_VX
	pop hl
	bit 7, a						;Moving right?
	call z, DecObjPatrol
	jr .fracDone
.noFracCarry
	push hl
	ld hl, O_VX
	add hl, de
	ld a, [hl]		;de + O_VX
	pop hl
	bit 7, a						;Moving left?
	call nz, DecObjPatrol
.fracDone
	pop af
	push hl
	ld h, d
	ld l, e
	set 3, l
	ld a, [hl]		;de + O_VX
	pop hl
	adc b
	ld b, a
	ld a, l
	adc 0
	ld l, a
	push hl
	ld h, d
	ld l, e
	set 3, l
	ld a, [hl]		;de + O_VX
	pop hl
	bit 7, a
	jr z, .store
	dec l
.store
	ld a, l
	inc de
	inc de
	ld [de], a		;de + O_X
	dec de
	dec de
	ld a, b
	inc de
	inc de
	inc de
	ld [de], a		;de + O_X + 1
	dec de
	dec de
	dec de
	ld a, c
	push hl
	ld h, d
	ld l, e
	set 2, l
	ld [hl], a		;de + O_XF
	pop hl
	ret

;Add VY to the 24-bit world Y position.  Same pixel counting as MoveObjX.
MoveObjY:
	push hl
	ld hl, O_YF
	add hl, de
	ld a, [hl]		;de + O_YF
	pop hl
	ld c, a
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld a, [hl]		;de + O_Y + 1
	pop hl
	ld b, a
	push hl
	ld hl, O_Y
	add hl, de
	ld a, [hl]		;de + O_Y
	pop hl
	ld l, a
	push hl
	ld hl, O_VY + 1
	add hl, de
	ld a, [hl]		;de + O_VY + 1
	pop hl
	add c
	ld c, a
	push af						;Keep the carry for the integer add
	jr nc, .noFracCarry
	push hl
	ld hl, O_VY
	add hl, de
	ld a, [hl]		;de + O_VY
	pop hl
	bit 7, a						;Moving down?
	call z, DecObjPatrol
	jr .fracDone
.noFracCarry
	push hl
	ld hl, O_VY
	add hl, de
	ld a, [hl]		;de + O_VY
	pop hl
	bit 7, a						;Moving up?
	call nz, DecObjPatrol
.fracDone
	pop af
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 3, l
	ld a, [hl]		;de + O_VY
	pop hl
	adc b
	ld b, a
	ld a, l
	adc 0
	ld l, a
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 3, l
	ld a, [hl]		;de + O_VY
	pop hl
	bit 7, a
	jr z, .store
	dec l
.store
	ld a, l
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 2, l
	ld [hl], a		;de + O_Y
	pop hl
	ld a, b
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 2, l
	ld [hl], a		;de + O_Y + 1
	pop hl
	ld a, c
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	ld [hl], a		;de + O_YF
	pop hl
	ret

ReverseObjX:
	push hl
	ld hl, O_VX + 1
	add hl, de
	ld a, [hl]		;de + O_VX + 1
	pop hl
	cpl
	add 1
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 3, l
	ld [hl], a		;de + O_VX + 1
	pop hl
	push hl
	ld h, d
	ld l, e
	set 3, l
	ld a, [hl]		;de + O_VX
	pop hl
	cpl
	adc 0
	push hl
	ld hl, O_VX
	add hl, de
	ld [hl], a		;de + O_VX
	pop hl
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	xor OF_FACELEFT
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	ret

ReverseObjY:
	push hl
	ld hl, O_VY + 1
	add hl, de
	ld a, [hl]		;de + O_VY + 1
	pop hl
	cpl
	add 1
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l
	set 3, l
	ld [hl], a		;de + O_VY + 1
	pop hl
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 3, l
	ld a, [hl]		;de + O_VY
	pop hl
	cpl
	adc 0
	push hl
	ld hl, O_VY
	add hl, de
	ld [hl], a		;de + O_VY
	pop hl
	inc de
	ld a, [de]		;de + O_FLAGS
	dec de
	xor OF_FACELEFT
	inc de
	ld [de], a		;de + O_FLAGS
	dec de
	ret

;Work out the object's tile-space collision box.
CalcObjBox:
	;ObjColL = X >> 3
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld l, a
	inc de
	inc de
	ld a, [de]		;de + O_X
	dec de
	dec de
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [ObjColL], a
	;ObjColR = (X + W*8 - 1) >> 3
	ld a, [ObjW]
	add a
	add a
	add a
	dec a
	ld c, a
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	add c
	ld l, a
	inc de
	inc de
	ld a, [de]		;de + O_X
	dec de
	dec de
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [ObjColR], a
	;ObjRowT = Y >> 3
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld a, [hl]		;de + O_Y + 1
	pop hl
	ld l, a
	push hl
	ld hl, O_Y
	add hl, de
	ld a, [hl]		;de + O_Y
	pop hl
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [ObjRowT], a
	;ObjRowB = (Y + H*8 - 1) >> 3
	ld a, [ObjH]
	add a
	add a
	add a
	dec a
	ld c, a
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld a, [hl]		;de + O_Y + 1
	pop hl
	add c
	ld l, a
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 2, l
	ld a, [hl]		;de + O_Y
	pop hl
	adc 0
	ld h, a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, l
	ld [ObjRowB], a
	ret

;Carry set if any tile in the object's box is solid.
ObjBoxSolid:
	ld a, [ObjRowT]
	ld c, a
.row
	ld a, [ObjColL]
	ld b, a
.col
	push bc
	call GetTileXY
	call IsTileSolid
	pop bc
	jr c, .solid
	inc b
	ld a, [ObjColR]
	cp b
	jr nc, .col
	inc c
	ld a, [ObjRowB]
	cp c
	jr nc, .row
	and a
	ret
.solid
	scf
	ret

;Keep worms inside the level vertically.
ClampObjY:
	push hl
	ld hl, O_Y
	add hl, de
	ld a, [hl]		;de + O_Y
	pop hl
	bit 7, a
	jr z, .checkBottom
	xor a
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 2, l
	ld [hl], a		;de + O_Y
	pop hl
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 2, l
	ld [hl], a		;de + O_Y + 1
	pop hl
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	ld [hl], a		;de + O_YF
	pop hl
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 3, l
	ld a, [hl]		;de + O_VY
	pop hl
	bit 7, a
	ret z
	call ReverseObjY
	ret
.checkBottom
	ld a, [LevelH]
	add a
	add a
	add a
	ld b, a
	ld a, [ObjH]
	add a
	add a
	add a
	ld c, a
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld a, [hl]		;de + O_Y + 1
	pop hl
	add c
	ld l, a
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 2, l
	ld a, [hl]		;de + O_Y
	pop hl
	adc 0
	ld h, a
	ld a, h
	or a
	jr nz, .clamp
	ld a, l
	cp b
	ret c
	ret z
.clamp
	ld a, b
	sub c
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld [hl], a		;de + O_Y + 1
	pop hl
	xor a
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 2, l
	ld [hl], a		;de + O_Y
	pop hl
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l
	set 2, l
	ld [hl], a		;de + O_YF
	pop hl
	push hl
	ld h, d
	ld l, e
	set 1, l
	set 3, l
	ld a, [hl]		;de + O_VY
	pop hl
	bit 7, a
	ret nz
	call ReverseObjY
	ret

;Compare the object's tile box with the player's.  Items are collected,
;hazards cost a life, and harmless objects (platforms) are ignored.
CheckObjPlayer:
	;Nothing is looked up here: ObjBehavTmp and the object's box were
	;cached in UpdateObject, and CalcPlayerBox has already run this frame.
	;PlayerColR < ObjColL?
	ld a, [ObjColL]
	ld b, a
	ld a, [PlayerColR]
	cp b
	jr c, .noHit
	;ObjColR < PlayerColL?
	ld a, [PlayerColL]
	ld b, a
	ld a, [ObjColR]
	cp b
	jr c, .noHit
	;PlayerRowB < ObjRowT?
	ld a, [ObjRowT]
	ld b, a
	ld a, [PlayerRowB]
	cp b
	jr c, .noHit
	;ObjRowB < PlayerRowT?
	ld a, [PlayerRowT]
	ld b, a
	ld a, [ObjRowB]
	cp b
	jr c, .noHit
	;Boxes overlap
	ld a, [ObjBehavTmp]
	and OTF_PICKUP
	jr nz, .pickup
	ld a, [ObjBehavTmp]
	and OTF_HAZARD
	jr nz, .hazard
.noHit
	ret
.pickup
	;Nothing can be picked up once he is dying
	ld a, [PlayerState]
	or a
	ret nz
	;Took it, so its placement record must not spawn it again
	push hl
	ld hl, O_REC
	add hl, de
	ld a, [hl]		;de + O_REC
	pop hl
	call ObjMarkSpent
	;What was it?  (ObjMarkSpent used C, so read the type afterwards.)
	ld a, [de]		;de + O_TYPE
	ld c, a
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	ld a, c
	cp OBJ_COIN
	jr z, .gotCoin
	cp OBJ_HEART
	jr z, .gotHeart
	cp OBJ_LASER
	jr z, .gotLaser
.gotCoin
	ld hl, Score
	inc [hl]
	jr .collectSound
.gotHeart
	ld a, [Hearts]
	cp MaxHearts
	jr nc, .collectSound2			;Already full
	inc a
	ld [Hearts], a
	jr .collectSound
.gotLaser
	ld a, [Status]
	or %10000000
	ld [Status], a
	jr nc, .collectSound2
.collectSound						;Play coin collect sound
	;The audio routine may clobber DE/BC, which the update loop still needs
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_COIN
	call AudioROM+$24
	pop bc
	pop de
	ret
.collectSound2						;Play extra life collect sound
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_EXTRA_LIFE
	call AudioROM+$24
	pop bc
	pop de
	ret
.hazard
	;Only hurts while the player is alive and not still flashing from the last hit
	jp PlayerHurt

;Read the current input - D-Pad
ReadPadDpad:
	ld a, %00100000				;Select D-pad
	ldh [rJOYP], a
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	cpl
	and %00001111				;Bit 0 = R, 1 = L, 2 = U, 3 = D
	ld [CurInputA], a
	ret

;Read the current input - Buttons
ReadPadButtons:
	ld a, %00010000				;Select buttons
	ldh [rJOYP], a
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	cpl
	and %00001111				;Bit 0 = A, 1 = B, 2 = Select, 3 = Start
	ld [CurInputB], a
	ret
	
;Set correct animations/frames for the player Hamburger Jones
AnimPlayer:
	ld a, [PlayerState]
	or a
	jr z, .Alive
	;Dead: hold the dead frame
	ld a, 6
	ld [HBJOAM+5], a
	xor a
	ld [AnimTimer], a
	ret
.Alive
	ld a, [ShootTimer]
	or a
	jr z, .CheckHurt
	dec a
	ld [ShootTimer], a
	ld a, 4							;Shoot frame
	ld [HBJOAM+5], a
	ret
.CheckHurt
	ld a, [InvulnTimer]
	or a
	jr z, .Normal
	dec a
	ld [InvulnTimer], a
	ld a, 5							;Hurt frame
	ld [HBJOAM+5], a
	ret
.Normal
	ld a, [PlayerGround]
	or a
	jr z, .Jump						;Airborne: use the jump frame
	ld a, [PlayerAnim]
	or a
	jr nz, .Walk
.Stand
	xor a
	ld [HBJOAM+5], a
	ld [AnimTimer], a				;Reset animation timer
	ret
.Jump
	ld a, 3
	ld [HBJOAM+5], a
	xor a
	ld [AnimTimer], a
	ret
.Walk
	ld a, [AnimTimer]
	or a
	jr z, .Walk_0
	dec a
	ld [AnimTimer], a
	ret
.Walk_0
	ld a, 15
	ld [AnimTimer], a
	ld a, [HBJOAM+5]				;Check animation frame
	cp a, 2
	jr c, .Walk_1
	jr .Walk_2
.Walk_1
	inc a
	jr .Walk_Set
.Walk_2
	ld a, 1
	jr .Walk_Set
.Walk_Set
	ld [HBJOAM+5], a
	ret

;RLE unpack: HL=src, DE=dst, BC=len (stops when BC==0)
RLE_Unpack:
.Loop
	ld a, b
	or c
	ret z
	ld a, [hli]
	bit 7, a
	jr nz, .rep
	and %01111111
	inc a
	ld [RLECount], a
.lit
	ld a, [hli]
	ld [de], a
	inc de
	dec bc
	ld a, b
	or c
	ret z
	ld a, [RLECount]
	dec a
	ld [RLECount], a
	jr nz, .lit
	jr .Loop
.rep
	and %01111111
	add 3
	ld [RLECount], a
	ld a, [hli]
	ld [RLEValue], a			;keep value aside: BC check below clobbers A
.repCopy
	ld a, [RLEValue]
	ld [de], a
	inc de
	dec bc
	ld a, b
	or c
	ret z
	ld a, [RLECount]
	dec a
	ld [RLECount], a
	jr nz, .repCopy
	jr .Loop

;Draw level column D (0..LevelW-1) directly to VRAM (LCD OFF only)
;VRAM col = D & 31, rows 0..17
DrawColumnDirect:
	ld a, [LevelW]
	cp d
	jr c, .blankDirect			;Column is past the right edge
	jr z, .blankDirect
	ld hl, LevelBuf
	ld e, d
	ld d, 0
	add hl, de					;HL = src row0
	ld a, e
	and 31
	ld e, a
	ld d, $98					;DE = dst row0
	ld b, 18
.row
	ld a, [hl]
	ld [de], a
	;src += LevelW
	push de
	push bc
	ld a, [LevelW]
	ld c, a
	ld b, 0
	add hl, bc
	pop bc
	pop de
	;dst += 32
	ld a, e
	add 32
	ld e, a
	jr nc, .NoSolidInc
	inc d
.NoSolidInc
	dec b
	jr nz, .row
	ret
.blankDirect
	ld a, d
	and 31
	ld e, a
	ld d, $98					;DE = dst row0
	ld b, 18
	xor a
.blankLoop
	ld [de], a
	ld a, e
	add 32
	ld e, a
	jr nc, .bNoInc
	inc d
.bNoInc
	dec b
	jr nz, .blankLoop
	ret

;Buffer level column D for VBlank copy. D may be >= LevelW -> blanks.
DrawColumnToBuf:
	ld a, d
	and 31
	ld [ColVRAM], a				;Save VRAM column FIRST (D is recycled below)
	ld a, d
	ld b, a						;Save column
	ld a, [LevelW]
	cp b
	jr c, .blankBuf				;Column is past the right edge
	jr z, .blankBuf
	ld hl, LevelBuf
	ld e, b
	ld d, 0
	add hl, de					;HL = src row0
	ld de, ColBuf
	ld b, 18
.row
	ld a,[hl]
	ld [de], a
	inc de
	push bc
	ld a, [LevelW]
	ld c, a
	ld b, 0
	add hl, bc
	pop bc
	dec b
	jr nz, .row
	jr .pend
.blankBuf
	ld hl, ColBuf
	ld b, 18
	xor a
.blankLoop
	ld [hli], a
	dec b
	jr nz, .blankLoop
.pend
	ld a, 1
	ld [ColPending], a
	ret
	
;Copy ColBuf -> VRAM column ColVRAM (call in VBlank)
CopyPendingCol:
	ld a, [ColPending]
	or a
	ret z
	xor a
	ld [ColPending], a
	ld hl, ColBuf				;src linear
	ld a, [ColVRAM]
	ld e, a
	ld d, $98					;DE = dst row0
	ld b, 18
.row
	ld a, [hli]
	ld [de], a		;write tile to VRAM
	ld a, e
	add 32
	ld e, a
	jr nc, .NoSolidInc
	inc d
.NoSolidInc
	dec b
	jr nz, .row
	ret

;Collision helper
;BC = Xpix (0..1119), DE = Ypix (0..143) -> A = tile ID (0 if outside)
;Player world pos: B = [PlayerX], C = [PlayerX+1] (high byte first)
GetTileAt:
	;Xtile = BC>>3
	push bc
	pop hl
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l						;HL = Xtile
	ld a, h
	or a
	jr nz, .Outside				;Xtile >= 256
	ld a, l
	ld b, a						;B = Xtile
	ld a, [LevelW]
	cp b
	jr c, .Outside				;Xtile is past the right edge
	jr z, .Outside
	;Ytile = DE>>3
	push de
	pop hl
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a, h
	or a
	jr nz, .Outside
	ld a,l
	cp 18
	jr nc, .Outside
	;HL = LevelBuf + Ytile*LevelW + Xtile
	ld c, a						;C = Ytile
	ld hl, LevelBuf
	ld a, [LevelW]
	ld e, a
	ld d, 0
	ld a, c
	or a
	jr z, .AddX
.Mul
	add hl, de
	dec c
	jr nz, .Mul
.AddX
	ld c, b
	ld b, 0
	add hl, bc
	ld a, [hl]
	ret
.Outside
	xor a
	ret

;A = tile at B = column, C = row (0 if outside the level).
;Clobbers B, HL and the flags only, so callers can keep DE live.
;callers can keep DE (the object pointer) live across the call.
GetTileXY:
	ld a, [LevelW]
	cp b
	jr c, .Outside				;Tile X is past the right edge
	jr z, .Outside
	ld a, c
	cp 18
	jr nc, .Outside
	;HL = RowPtrs[C] + B
	ld a, c
	add a
	add LOW(RowPtrs)
	ld l, a
	ld a, 0
	adc HIGH(RowPtrs)
	ld h, a
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ld c, b
	ld b, 0
	add hl, bc
	ld a, [hl]
	ret
.Outside
	xor a
	ret

;Select the collision list for the current level
;HL = collision table
SetCollTable:
	ld a, l
	ld [CollTable], a
	ld a, h
	ld [CollTable+1], a
	ret

;Look up the collision type for a tile ID using the current level's list
;A = tile ID -> A = collision type (see CollEmpty..CollConveyorR)
;Clobbers A and HL only, so callers can keep DE live across the call.
GetCollType:
	ld l, a
	ld h, 0
	ld a, [CollTable]
	add l
	ld l, a
	ld a, [CollTable + 1]
	adc h
	ld h, a
	ld a, [hl]
	ret

;Check if tile is solid
;A = tile ID -> carry set if the tile is solid
IsTileSolid:
	call GetCollType
	cp CollSolid
	jr z, .Solid
	cp CollConveyorL				;Conveyors are walkable surfaces
	jr z, .Solid
	cp CollConveyorR
	jr z, .Solid
	and a							;Empty and deadly: not solid
	ret
.Solid
	scf
	ret
	
WaitVBL:								;Wait for V-Blank (145 frames)
	ld a, [rLY]
	cp 144
	jr nz, WaitVBL
	ret

WaitFrameTick:
	ld a, [rLY]						;Wait for V-Blank (145 frames)
	cp 144
	jr nc, WaitFrameTick
.WaitFrameTick2
	ld a, [rLY]						;Wait for V-Blank (145 frames)
	cp 144
	jr c, .WaitFrameTick2
	ret

;"You lose!" screen
PlayerLose:
	;Camera reset
	xor a
	ld [CameraX], a
	ld [CameraX+1], a
	ld [CameraTile], a
	ld [ColPending], a
	ld [rSCX], a
	ld [rSCY], a
	ld a, %10010001					;Turn on screen and BG layer, set bank to $8000
	ld [rLCDC], a

	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop

.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call ClearSpace
	
.InitFont							;Load font tiles
	ld hl, $8300					;Address in VRAM
	ld de, FontTiles				;Start offset of tile data
	ld bc, FontTilesEnd - FontTiles	;Total size of tile data
	call CopyFont
	
.InitLoseText						;Display "You lose!" text
	ld hl, $98C6					;Address in VRAM
	ld de, TextLose
	call CopyText
	
.PlayGhostSound
	ld a, MUS_GAME_OVER				;Play "you lose" music
	call LoadMusic
	
.ScreenOn
	ld a, [rLCDC]
	or %10000000
	ld [rLCDC], a
	
.LoseLoop							;Wait for Start to be pressed
	call LoseInput
	call AudioFrame
	call WaitFrameTick
	jr .LoseLoop
	
LoseInput:
	ld a, %00010000						;Check A, B, Start & Select
    ldh [rJOYP], a
    ldh a, [rJOYP]
    ldh a, [rJOYP]						;Multiple read to prevent input lag
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
	cpl
    and %00001111
	ld [CurInputB], a
    ld d, a
	
	ld a, d
	and JOYP_START						;If input, then continue		
	jr z, .Released

	ld a, [StartPrev]
	or a
	jr nz, .PressedAlready
	
	ld a, 1
	ld [StartPrev], a
	jp Title
	
.PressedAlready
	ld a, 1
	ld [StartPrev], a
	ret
	
.Released
	xor a
	ld [StartPrev], a
	ret
	
;Ending screen
EndScreen:
	;Camera reset
	xor a
	ld [CameraX], a
	ld [CameraX+1], a
	ld [CameraTile], a
	ld [ColPending], a
	ld [rSCX], a
	ld [rSCY], a
	ld a, %10010001					;Turn on screen and BG layer, set bank to $8000
	ld [rLCDC], a

	ld a, [rLCDC]					;Turn off screen until new data is loaded
	and %01111111
	ld [rLCDC], a
	nop

.CleanUp							;"Clean up" the screen's tile data
	ld hl, $9800
	ld bc, $9FFF - $9800
	call ClearSpace
	
.InitFont							;Load font tiles
	ld hl, $8300					;Address in VRAM
	ld de, FontTiles				;Start offset of tile data
	ld bc, FontTilesEnd - FontTiles	;Total size of tile data
	call CopyFont
	
.InitEndText						;Display "The end" text
	ld hl, $9886					;Address in VRAM
	ld de, TextEnd1
	call CopyText
	
	ld hl, $9900					;Display "Congratulations" text
	ld de, TextEnd2					;Adress in VRAM
	call CopyText
	
.PlayWinSong						;Play win music
	ld a, MUS_TITLE
	call LoadMusic
	
.ScreenOn
	ld a, [rLCDC]
	or %10000000
	ld [rLCDC], a
	
.WinLoop								;Wait for Start to be pressed
	call WinInput
	call AudioFrame
	call WaitFrameTick
	jr .WinLoop
	
WinInput:
	ld a, %00010000						;Check A, B, Start & Select
    ldh [rJOYP], a
    ldh a, [rJOYP]
    ldh a, [rJOYP]						;Multiple read to prevent input lag
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
    ldh a, [rJOYP]
	cpl
    and %00001111
	ld [CurInputB], a
    ld d, a
	
	ld a, d
	and JOYP_START						;If input, then continue		
	jr z, .Released

	ld a, [StartPrev]
	or a
	jr nz, .PressedAlready
	
	ld a, 1
	ld [StartPrev], a
	jp Credits
	
.PressedAlready
	ld a, 1
	ld [StartPrev], a
	ret
	
.Released
	xor a
	ld [StartPrev], a
	ret

CopyMap:

.StartRow
	push bc
	
.CopyRow
	ld a, [de]
	ld [hli], a
	inc de
	dec c
	jr nz, .CopyRow
	
.EndRow
	ld a, [CopyNum]					;Get tile skip amount (from RAM as we ran out of registers)
	push bc
	ld b, a
	ld a, l
	add b
	pop bc
	jr nc, .NextRow
	inc h

.NextRow
	ld l, a
	pop bc
	dec b
	jr nz, .StartRow
	ret

Clear:								;Fill in both tilemaps with white space
	xor a
	ld [hli], a
	dec bc
	ld a, b
	or c
	jr nz, Clear
	ret
	
ClearSpace:							;Fill in both tilemaps with space text character
	ld a, $30
	ld [hli], a
	dec bc
	ld a, b
	or c
	jr nz, ClearSpace
	ret
	
Copy:								;Multi-purpose data copy function
	ld a, [de]
	ld [hli], a
	inc de
	dec bc
	ld a, b
	or c
	jr nz, Copy
	ret
	
CopyFont:							;Copy 1-bit font tile data
	ld a, [de]
	ld [hli], a						;Load twice to convert to 2-bit
	ld [hli], a
	inc de
	dec bc
	ld a, b
	or c
	jr nz, CopyFont
	ret	
	
BuildShadowOAM:						;Build the 40-entry shadow OAM
	;Hide the entries that were in use last frame.  A Y of 0 parks a
	;sprite above the screen, so only those entries need touching instead of
	;all 160 bytes.  The attribute byte is cleared too: ExpandObjToShadow ORs
	;the flip bits into it, so it has to start from zero.
	ld a, [OAMCursor]
	or a
	jr z, .hidden
	ld b, a
	ld hl, OAMRAM
	xor a
.hideEntry
	ld [hl], a						;Y = 0 hides this sprite
	inc hl
	inc hl
	inc hl							;Skip X and tile
	ld [hl], a						;Clear the flip bits
	inc hl							;Next OAM entry
	dec b
	jr nz, .hideEntry
.hidden
	xor a
	ld [OAMCursor], a				;Start filling again at entry 0

	;Player: always the first object record, at OAM entry 0
	ld hl, HBJOAM
	ld de, TempObjRAM
	ld b, 8
.copyPlayer
	ld a, [hli]
	ld [de], a
	inc de
	dec b
	jr nz, .copyPlayer
	call ExpandObjToShadow
	;Cursor = player width * height (9 for a 3x3 player)
	ld a, [TempW]
	ld b, a
	ld a, [TempH]
	ld c, a
	xor a
.playerCount
	add b
	dec c
	jr nz, .playerCount
	ld [OAMCursor], a

	;Then enemies and items
	xor a
	ld [ObjIndex], a
.loopObj
	ld a, [ObjIndex]
	cp OBJ_COUNT
	ret nc
	;HL = Objects + index * 16
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	ld de, Objects
	add hl, de
	ld a, [hl]
	cp OBJ_NONE
	jr z, .next
	call ObjVisible
	jr nc, .next
	call FillObjTemp
	;Count = w * h
	ld a, [TempW]
	ld b, a
	ld a, [TempH]
	ld c, a
	xor a
.count
	add b
	dec c
	jr nz, .count
	;Does it fit in the remaining OAM?
	ld b, a
	ld a, [OAMCursor]
	add b
	cp 41
	jr nc, .next
	ld [TempX], a
	;ExpandObjToShadow adds the start value to OAMRAM as a byte offset,
	;so convert the OAM entry index to bytes (x4).
	ld a, [OAMCursor]
	add a
	add a
	ld [TempObjRAM], a
	call ExpandObjToShadow
	ld a, [TempX]
	ld [OAMCursor], a
	cp 40
	jr nc, .done
.next
	ld hl, ObjIndex
	inc [hl]
	jr .loopObj
.done
	ret

;Carry set if the object is near the visible screen.
ObjVisible:
	push hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_X + 1
	pop hl
	ld e, a
	push hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_X
	pop hl
	ld d, a
	ld a, [CameraX]
	ld c, a
	ld a, [CameraX + 1]
	ld b, a
	ld a, e
	sub c
	ld e, a
	ld a, d
	sbc b
	ld d, a
	ld a, d
	or a
	jr nz, .hide
	ld a, e
	cp 168
	jr nc, .hide
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_Y
	pop hl
	or a
	jr nz, .hide
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_Y + 1
	pop hl
	cp 160
	jr nc, .hide
	scf
	ret
.hide
	and a
	ret

;Copy one object's fields into the 8-byte TempObjRAM record.
;Layout must match ObjRAM: start entry, W, H, X, Y, frame, ID, flip.
FillObjTemp:
	push hl
	ld a, [hl]
	call GetObjEntry
	push hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_W
	pop hl
	ld [TempObjRAM+1], a
	ld [TempW], a
	push hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_H
	pop hl
	ld [TempObjRAM+2], a
	ld [TempH], a
	pop hl
	;screenX = O_X - CameraX
	push hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_X + 1
	pop hl
	ld e, a
	push hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_X
	pop hl
	ld d, a
	ld a, [CameraX]
	ld c, a
	ld a, [CameraX + 1]
	ld b, a
	ld a, e
	sub c
	ld e, a
	ld a, d
	sbc b
	ld a, e
	ld [TempObjRAM+3], a
	;baseY = O_Y + 16 (OAM Y offset)
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_Y + 1
	pop hl
	add 16
	ld [TempObjRAM+4], a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + O_FRAME
	pop hl
	ld [TempObjRAM+5], a
	ld a, [hl]
	ld [TempObjRAM+6], a
	push hl
	inc hl
	ld a, [hl]		;hl + O_FLAGS
	pop hl
	and OF_FACELEFT
	jr z, .noFlip
	ld a, $F0
	jr .setFlip
.noFlip
	xor a
.setFlip
	ld [TempObjRAM+7], a
	ret

ExpandObjToShadow:
	ld hl, TempObjRAM
	ld de, OAMRAM
	
	xor a							;First, clear variables
	ld [TempTX], a
	ld [TempTY], a
	ld [TempTilesCnt], a
	
	ld a, [hli]						;Byte 1: Starting OAM entry
	ld [TempStartOAM], a
	
	ld a, [hli]						;Byte 2: Object width (in tiles)
	ld [TempW], a
	
	ld a, [hli]						;Byte 3: Object height (in tiles)
	ld [TempH], a
	
	ld a, [hli]						;Byte 4: Object X position
	ld [TempBaseX], a
	
	ld a, [hli]						;Byte 5: Object Y position
	ld [TempBaseY], a
	
	ld a, [hli]						;Byte 6: Current frame
	ld [TempFrame], a
	
	ld a, [hli]						;Byte 7: Map/sprite index
	ld [TempObjID], a
	
	ld a, [hli]						;Byte 8: X/Y flip (xxxx yyyy)
	ld [TempFlip], a
	
	;Determine if flips are active
	ld a, [TempFlip]
	and %11110000
	ld [XFlip], a
	ld a, [TempFlip]
	and %00001111
	ld [YFlip], a
	
	;Adjust base X/Y values based on flip values
.CheckXFlip
	ld a, [XFlip]
	or a
	jr z, .InitXNoFlip
.InitXFlip
	ld a, [TempBaseX]
	ld c, a
	ld a, [TempW]
	ld b, a
	ld a, c
	inc b
.InitXMult
	add 8
	dec b
	jr nz, .InitXMult
	ld [TempBaseX], a
.InitXNoFlip

.CheckYFlip
	ld a, [YFlip]
	or a
	jr z, .InitYNoFlip
.InitYFlip
	ld a, [TempBaseY]
	sub 8
	ld c, a
	ld a, [TempH]
	ld b, a
	ld a, c
.InitYMult
	add 8
	dec b
	jr nz, .InitYMult
	ld [TempBaseY], a
.InitYNoFlip

.ClearTileNum
	;Clear tile number
	xor a	
	ld [TempTilesCnt], a
	ld [TempTile], a
	
	;Multiply width*height
.Multiply
	xor a
	ld [TempTilesCnt], a
	ld a, [TempW]
	ld b, a
	ld a, [TempH]
	ld c, a
.MultiplyLoop
	ld a, [TempTilesCnt]
	add b
	ld [TempTilesCnt], a
	dec c
	jr nz, .MultiplyLoop
	
	;Resolve this object's frame once, then walk its tile list
	call GetFramePtr				;HL = first tile of the frame

	;Get start of OAM entry
	ld a, [TempStartOAM]
	add e
	ld e, a
	jr nc, .Expand2
	inc d
.Expand2
	;Get W and H values
	ld a, [TempW]
	ld b, a
	ld a, [TempH]
	ld c, a
	
	ld a, [TempBaseY]				;Set effective Y address as base
	ld [TempEffTY], a

.DoCol
	ld a, [TempTY]					;Check if any rows remaining
	cp c
	ret z							;Return if done
	
.DoRow
	xor a
	ld [TempTX], a					;Set effective X address as base
	ld a, [TempBaseX]
	ld [TempEffTX], a
	
.RowLoop
	ld a, [TempTX]					;Check if any columns remaining
	cp b
	jp z, .DoneRow

	ld a, [XFlip]					;If so, then check X flip
	or a
	ld a, [TempEffTX]
	jr nz, .Flip
.NoFlip
	add 8							;If not flipped, then add 8 for next column
	ld [TempEffTX], a
	jr .GetID
.Flip
	sub 8							;If flipped, then subtract 8 for next column
	ld [TempEffTX], a

.GetID
	;Take the next tile of the frame.  HL walks the list, so the frame
	;lookup and the frame * size multiply happen once per object.
	ld a, [hli]
	ld [TempTileID], a

.ShadCopy
	ld a, [TempEffTY]				;Load effective Y address
	ld [de], a
	inc de
	ld a, [TempEffTX]				;Load effective X address
	ld [de], a
	inc de
	ld a, [TempTileID]				;Load tile number
	ld [de], a
	inc de
	
	ld a, [YFlip]					;Load Y flip
	or a
	jr z, .ShadCopy2
	ld a, [de]
	or %01000000
	ld [de], a
.ShadCopy2
	ld a, [XFlip]					;Load X flip
	or a
	jr z, .ShadCopy3
	ld a, [de]
	or %00100000
.ShadCopy3
	ld [de], a
	ld a, [TempTX]					;Also increase X count
	inc a
	ld [TempTX], a
.ShadCopy4
	inc de
	jp .RowLoop
	
.DoneRow
	xor a							;Reset X count
	ld [TempTX], a
	ld a, [TempTY]					;Increment Y count
	inc a
	ld [TempTY], a
	ld a, [YFlip]
	or a
	ld a, [TempEffTY]
	jr nz, .FlipY
.NoFlipY
	add 8
	ld [TempEffTY], a
	jp .DoCol
.FlipY
	sub 8
	ld [TempEffTY], a
	jp .DoCol

;HL = ObjFramesList[TempObjID] + TempFrame * (W*H)
;TempTilesCnt must already hold W*H (see ExpandObjToShadow).  Keeps DE.
GetFramePtr:
	push de
	ld a, [TempObjID]
	add a							;2 bytes per table entry
	ld l, a
	ld h, 0
	ld de, ObjFramesList
	add hl, de
	ld a, [hli]
	ld [FramePtrLo], a
	ld a, [hl]
	ld [FramePtrHi], a
	ld a, [TempFrame]
	or a
	jr z, .done					;Frame 0 starts at the list pointer
	ld b, a
.addSize
	ld a, [TempTilesCnt]
	ld c, a
	ld a, [FramePtrLo]
	add c
	ld [FramePtrLo], a
	ld a, [FramePtrHi]
	adc 0
	ld [FramePtrHi], a
	dec b
	jr nz, .addSize
.done
	ld a, [FramePtrLo]
	ld l, a
	ld a, [FramePtrHi]
	ld h, a
	pop de
	ret
	

ClearOAM:							;Fill in the OAM data with empty data (or any other byte specified)
	ld [hli], a
	dec b
	jr nz, ClearOAM
	ret

;Copy DMA routine
DMARoutine:
	ldh [rDMA], a

	ld  a, 40
.wait
	dec a
	jr  nz, .wait
	ret
DMARoutineEnd:

;Specialized text data copy function	
CopyText:
	ld a, [de]						;Get current byte from source
	inc de
	dec bc
	cp $FF
	jr z, .CopyDone
	or a							;Check if the value is 0
	jr nz, .WriteByte				;If not, then write to VRAM
	
	ld a, h							;Otherwise, advance to next "row"
	and a							;Get sign
	ld a, l
	and a, $1F						;Get current position in row ($20 = length of row)

	push bc							;Otherwise, add to total position
	push de
	ld b, a
	ld a, $20
	sub b
	pop bc
	
	add l
	ld l, a
	pop bc
	jr nc, .NoCarryAdd
	inc h
.NoCarryAdd
	jr .CheckDone
	
.WriteByte
	add a, $10						;Convert ASCII values to tile values by adding $10 to each character
	ld [hli], a						;Then write to VRAM
	jr .CheckDone

.CheckDone							;Check if done copying
	ld a, b
	or c
	jr nz, CopyText
	
.CopyDone
	ret

;Specialized text data copy function for intro
;Starts at HL and stops at $FF.  A 0 moves to the start of the next row.
CopyTextIntro:
	ld a, [de]						;Get current byte from source
	inc de
	cp $FF
	ret z
	or a							;Check if the value is 0
	jr nz, .WriteByte				;If not, then write to VRAM
	ld a, l
	and $1F							;Get current position in row ($20 = length of row)
	ld b, a
	ld a, $20
	sub b
	add l
	ld l, a
	jr nc, CopyTextIntro
	inc h
	jr CopyTextIntro
.WriteByte
	add a, $80						;Convert ASCII values to tile values
	ld [hli], a						;Then write to VRAM
	jr CopyTextIntro

SwitchBank:								;Switch the current bank
	ld a, [CurBank]						;Load bank number from RAM
	ld [$2000], a
	ret

;---------------------------------------------------------
; PRO-PACK Unpack Routine - Gameboy, Method 2
;
; On entry,
;   HL points to PACKED data in ROM
;   DE points to RAM area for the UNPACKED data
; On exit,
;   all general purpose registers are undefined - A,B,C,D,E,H,L.
;   ROM bank not preserved
;---------------------------------------------------------

Unpack:
        LD BC,HDLEN
        ADD HL,BC
        SCF
        LD A,[HL+]      ; NOTE: This data fetch requires that the data
        ADC A,A         ; pointed to by HL is in one ROM bank and that the
        ADD A,A         ; fetch will not cross ROM boundaries.
        JP XLOOP

;---------------------------------------------------------

FETCH3:
        LD A,[hl+]
        ADC A,A
        jr BACK3
FETCH4:
        LD A,[hl+]
        ADC A,A
        jr BACK4
FETCH5:
        LD A,[hl+]
        ADC A,A
        Jr BACK5
FETCH6:
        LD A,[hl+]
        ADC A,A
        Jr BACK6
FETCH7:
        LD A,[hl+]
        ADC A,A
        jr BACK7
RAW:
        LD C,4
X4BITS:
        ADD A,A
        JR Z,FETCH7
BACK7:
        RL B
        DEC C
        JR NZ,X4BITS

        PUSH AF
        LD A,3
        ADD A,B
        ADD A,A
        LD C,A
RAWLPB:
        LD A,[hl+]
        LD [DE],A
        INC DE

        LD A,[hl+]
        LD [DE],A
        INC DE

        DEC C
        JR NZ,RAWLPB

        POP AF
        Jr XLOOP

;---------------------------------------------------------

FETCH0:
        LD A,[hl+]
        ADC A,A
        JR C,SMALLS
GETLEN:
        ADD A,A
        JR Z,FETCH3
BACK3:
        RL C
        ADD A,A
        JR Z,FETCH4
BACK4:
        JR NC,COPY
        ADD A,A
        JR Z,FETCH5
BACK5:
        DEC C
        PUSH HL

        LD H,A
        LD A,C
        ADC A,A
        LD C,A
        CP 9
        LD A,H

        POP HL
        JR Z,RAW

;---------------------------------------------------------

COPY:
        ADD A,A
        JR Z,FETCH6
BACK6:
        JR NC,BYTEDISP
        ADD A,A
        JR NZ,SKIP0
        LD A,[hl+]
        ADC A,A
SKIP0:
        RL B
        ADD A,A
        JR NZ,SKIP1
        LD A,[hl+]
        ADC A,A
SKIP1:
        JR C,BIGDISP
        INC B
        DEC B
        JR NZ,BYTEDISP
        INC B
ANOTHER:
        ADD A,A
        JR NZ,DISPX
        LD A,[hl+]
        ADC A,A
DISPX:
        RL B
BYTEDISP:
        PUSH AF
        LD A,E
        SUB [HL]
        PUSH HL
        LD L,A
        LD A,D
        SBC A,B
        LD H,A
        DEC HL
BYTELP:
        LD A,[hl+]
        LD [DE],A
        INC DE
        DEC C
        JR NZ,BYTELP

        POP HL
        INC HL

        POP AF
        JR XLOOP

;---------------------------------------------------------

GETBITS:
        LD A,[hl+]
        ADC A,A
        JR C,STRING
XBYTE:
        ld b,a          ; Took out 'push af' - JF, 99-Jul-25
        LD A,[hl+]
        LD [DE],A
        INC DE
        ld a,b          ; Took out 'pop af' - JF, 99-Jul-25
XLOOP:
        ADD A,A
        JR C,CHKZ

        ld b,a          ; Took out 'push af' - JF, 99-Jul-25
        LD A,[hl+]
        LD [DE],A
        INC DE
        ld a,b          ; Took out 'pop af' - JF, 99-Jul-25

        ADD A,A
        JR NC,XBYTE
CHKZ:
        JR Z,GETBITS

;---------------------------------------------------------

STRING:
        LD BC,2
        ADD A,A
        JR Z,FETCH0
        JR NC,GETLEN
SMALLS:
        ADD A,A
        JR Z,FETCH1
BACK1:
        JR NC,BYTEDISP

        INC C
        ADD A,A
        JR Z,FETCH2
BACK2:
        JR NC,COPY

        LD C,[HL]
        INC HL
        INC C
        DEC C
        JR Z,OVERNOUT

        PUSH AF

        LD A,C
        ADD A,8
        LD C,A

        POP AF
        Jr COPY

;---------------------------------------------------------

BIGDISP:
        ADD A,A
        JR NZ,SKIP2
        LD A,[hl+]
        ADC A,A
SKIP2:
        RL B
        SET 2,B
        ADD A,A
        JR NZ,SKIP3
        LD A,[hl+]
        ADC A,A
SKIP3:
        JR C,BYTEDISP
        Jr ANOTHER
FETCH1:
        LD A,[hl+]
        ADC A,A
        jr BACK1
FETCH2:
        LD A,[hl+]
        ADC A,A
        jr BACK2
OVERNOUT:
        ADD A,A
        JR NZ,CHECK4END

        LD A,[hl+]
        ADC A,A
CHECK4END:
        JR C,XLOOP
        RET

;**********************************************************************************************
;*                               Graphics data                                                *
;**********************************************************************************************

SECTION "GFX1", ROM0 [$2000]
TitleTiles:
	incbin "GFX/RNC/TITLE.GFX"
TitleMap:
	incbin "GFX/TITLE.MAP"
LogoTiles:
	incbin "GFX/RNC/LOGO.GFX"
LogoMap:
	incbin "GFX/LOGO.MAP"
GrassTiles:
	incbin "GFX/RNC/GRASS.GFX"
WaterTiles:
	incbin "GFX/RNC/WATER.GFX"
FactoryTiles:
	incbin "GFX/RNC/FACTORY.GFX"
FontTiles:
	incbin "GFX/FONT.GFX"
FontTilesEnd:
HBJTiles:
	incbin "GFX/HBJONES.GFX"
HBJTilesEnd:
ItemTiles:
	incbin "GFX/ITEMS.GFX"
ItemTilesEnd:
LaserGunTiles:
	incbin "GFX/LASERGUN.GFX"
LaserGunTilesEnd:
HUDTiles:
	incbin "GFX/HUD.GFX"
HUDTilesEnd:
ExplodeTiles:
	incbin "GFX/EXPLODE.GFX"
ExplodeTilesEnd:
AppleTiles:
	incbin "GFX/APPLE.GFX"
AppleTilesEnd:
PumpkinTiles:
	incbin "GFX/PUMPKIN.GFX"
PumpkinTilesEnd:
BananaTiles:
	incbin "GFX/BANANA.GFX"
BananaTilesEnd:
CrabTiles:
	incbin "GFX/CRAB.GFX"
CrabTilesEnd:
ClamChowderTiles:
	incbin "GFX/CLAMCHOW.GFX"
ClamChowderTilesEnd:
CCBowlTiles:
	incbin "GFX/CCBOWL.GFX"
CCBowlTilesEnd:
OrangeTiles:
	incbin "GFX/ORANGE.GFX"
OrangeTilesEnd:
GummyBearTiles:
	incbin "GFX/GUMMYB.GFX"
GummyBearTilesEnd:
GummyWormTiles:
	incbin "GFX/GUMMYW.GFX"
GummyWormTilesEnd:
TomatoTiles:
	incbin "GFX/TOMATO.GFX"
TomatoTilesEnd:



;**********************************************************************************************
;*                               Tile collision map data                                      *
;**********************************************************************************************

;Key: 0 = Empty; 1 = Solid; 2 = Deadly; 3 = Conveyor belt left; 4 = Conveyor belt right

GrassColl:
	db 0,1,1,1,1,0,0,2
WaterColl:
	db 0,1,2,1
FactoryColl:
	db 0,1,1,1,3,2,4
	
SECTION "LevelData", ROMX
Level11RLE:
	incbin "LEVELS/RLE/LEVEL11.RLE"
Level12RLE:
	incbin "LEVELS/RLE/LEVEL12.RLE"
Level13RLE:
	incbin "LEVELS/RLE/LEVEL13.RLE"
Level21RLE:
	incbin "LEVELS/RLE/LEVEL21.RLE"
Level22RLE:
	incbin "LEVELS/RLE/LEVEL22.RLE"
Level31RLE:
	incbin "LEVELS/RLE/LEVEL31.RLE"
Level32RLE:
	incbin "LEVELS/RLE/LEVEL32.RLE"

;**********************************************************************************************
;*                               Level object placement                                       *
;**********************************************************************************************
;Each record: db type, xTile, yTile, flags
;yTile is the floor row.  The object is placed with its feet on that row.
;flags bit 0 = start moving left (or up for worms).
;Add/remove records here to populate a stage.  $FF ends the list.
;To see the stage with a column ruler:  python PLACE.PY map 11
;To get a ready-to-paste record:       python PLACE.PY rec 11 crab 68

LevelObjTable:
	dw Level11Objects
	dw Level12Objects
	dw Level13Objects
	dw Level21Objects
	dw Level22Objects
	dw Level31Objects
	dw Level32Objects

Level11Objects:
	db OBJ_APPLE,     8,  7, 0
	db OBJ_APPLE,     62,  6, 0
	;db OBJ_APPLE,  	  72, 10, 0
	db OBJ_APPLE,	  81, 10, 0
	db OBJ_PUMPKIN,   33, 6, 0
	;db OBJ_PUMPKIN,   88, 10, 0
	db OBJ_PUMPKIN,	  92, 10, 0
	;db OBJ_APPLE,	  100, 10, 0
	db OBJ_APPLE,	  114, 8, 0
	db OBJ_APPLE,     128, 10, 0
	db OBJ_LASER,    	4, 7, 0
	db OBJ_COIN,    8, 3, 0
	db OBJ_COIN,    44, 7, 0
	db OBJ_HEART,   52, 5, 0
	db OBJ_COIN,    72, 7, 0
	db OBJ_COIN,    77, 8, 0
	db OBJ_PLATFORM_V,	80, 8, 0
	;db OBJ_COIN,      88, 8, 0
	db OBJ_HEART,     84, 6, 0
	db OBJ_COIN,      95, 7, 0
	db OBJ_COIN,      100, 7, 0
	db OBJ_COIN,      117, 7, 0
	db OBJ_COIN,      128, 7, 0
	db $FF

Level12Objects:
	db OBJ_COIN,     4,  9, 0
	db OBJ_APPLE,     6,  10, 0
	db OBJ_COIN,	14, 8, 0
	;db OBJ_APPLE,  27, 10, 0
	db OBJ_COIN,  28, 8, 0
	db OBJ_PUMPKIN, 33, 10, 0
	db OBJ_HEART,   36, 10, 0
	db OBJ_PLATFORM_U, 39, 8, 0
	db OBJ_LASER, 	39, 6, 0
	db OBJ_COIN,    40, 6, 0
	db OBJ_PUMPKIN, 48, 10, 0
	db OBJ_PUMPKIN, 58, 6, 0
	db OBJ_COIN,   63, 8, 0
	db OBJ_COIN, 72, 7, 0
	db OBJ_COIN, 82, 6, 0
	db OBJ_APPLE, 89, 6, 0
	db OBJ_COIN, 99, 8, 0
	db OBJ_PUMPKIN, 103, 10, 0
	db OBJ_COIN, 108, 9, 0
	db OBJ_APPLE, 111, 10, 0
	db OBJ_BANANA, 132, 10, 0
	db $FF

Level13Objects:
	db $FF

Level21Objects:
	db OBJ_COIN,      6, 8, 0
	db OBJ_CRAB,     8, 11, 0
	db OBJ_COIN,     14, 8, 0
	db OBJ_COIN,  20, 9, 0
	;db OBJ_COIN,  21, 6, 0
	db OBJ_CLAM, 24, 9, 0
	db OBJ_COIN,     28, 9, 0
	db OBJ_LASER,   33, 5, 0
	db OBJ_HEART,   34, 5, 0
	db OBJ_COIN, 	38, 9, 0
	db OBJ_COIN,    49, 10, 0
	db OBJ_COIN,    52, 8, 0
	db OBJ_CRAB,    56, 12, 0
	db OBJ_CLAM,    62, 9, 0
	db OBJ_COIN,    79, 8, 0
	db OBJ_COIN,    86, 6, 0
	db OBJ_CLAM,    89, 8, 0
	db OBJ_COIN,    96, 10, 0
	db OBJ_CRAB,    101, 11, 0
	db OBJ_HEART,   107, 10, 0
	db OBJ_COIN,    110, 9, 0
	db $FF

Level22Objects:
	db OBJ_COIN,      4, 10, 0
	db OBJ_CRAB,   8, 11, 0
	db OBJ_CLAM,     13, 7, 0
	db OBJ_LASER,     20,  9, 0
	db OBJ_COIN,     28, 9, 0
	;db OBJ_LASER,    98, 11, 0
	db OBJ_COIN,     37, 11, 0
	db OBJ_CLAM,     39, 11, 0
	db OBJ_COIN,     43, 9, 0
	db OBJ_CLAM,     49, 8, 0
	db OBJ_COIN,     57, 12, 0
	db OBJ_CRAB,     58, 12, 0
	db OBJ_COIN,     65, 10, 0
	db OBJ_COIN,     85, 9, 0
	db OBJ_COIN,     90, 9, 0
	db OBJ_CRAB,     99, 11, 0
	db OBJ_ORANGE,   106, 11, 0
	db $FF

Level31Objects:
	db OBJ_COIN,    4, 12, 0
	db OBJ_GUMMYBEAR,  8, 12, 0
	db OBJ_GUMMYWORM,  62, 10, 0
	db OBJ_LASER, 13, 11, 0
	db OBJ_COIN,   32, 8, 0
	db OBJ_HEART,  35, 12, 0
	db OBJ_GUMMYWORM, 40, 10, 0
	db OBJ_COIN,     46, 9, 0
	db OBJ_COIN, 60, 10, 0
	db OBJ_COIN, 68, 10, 0
	db OBJ_COIN, 76, 9, 0
	db OBJ_HEART,   81, 9, 0
	db OBJ_COIN, 84, 10, 0
	db OBJ_COIN, 90, 10, 0
	db OBJ_GUMMYBEAR, 96, 10, 0
	db OBJ_COIN, 101, 10, 0
	db $FF

Level32Objects:
	db OBJ_COIN,     5, 10, 0
	db OBJ_GUMMYWORM,     15, 9, 0
	db OBJ_COIN,   20, 9, 0
	db OBJ_GUMMYWORM, 28, 8, 0
	db OBJ_LASER,  34, 10, 0
	db OBJ_GUMMYBEAR,  50, 10, 0
	db OBJ_COIN,     54, 10, 0
	db OBJ_COIN,     58, 10, 0
	;db OBJ_GUMMYWORM,   64, 11, 0
	db OBJ_GUMMYBEAR, 70, 12, 0
	db OBJ_COIN, 72, 10, 0
	db OBJ_PLATFORM_U, 81, 11, 0
	db OBJ_HEART, 83, 4, 0
	db OBJ_COIN, 89, 11, 0
	db OBJ_GUMMYWORM, 103, 13, 0
	db OBJ_GUMMYBEAR, 120, 14, 0
	db OBJ_TOMATO, 147, 14, 0
	db $FF

;**********************************************************************************************
;*                               Character frame data                                         *
;**********************************************************************************************
ObjFramesList:
	dw HBJonesFrames		;OBJ_PLAYER
	dw AppleFrames			;OBJ_APPLE
	dw PumpkinFrames		;OBJ_PUMPKIN
	dw BananaFrames			;OBJ_BANANA
	dw CrabFrames			;OBJ_CRAB
	dw ClamChowderFrames	;OBJ_CLAM
	dw OrangeFrames			;OBJ_ORANGE
	dw GummyBearFrames		;OBJ_GUMMYBEAR
	dw GummyWormFrames		;OBJ_GUMMYWORM
	dw TomatoFrames			;OBJ_TOMATO
	dw CoinFrame			;OBJ_COIN
	dw HeartFrame			;OBJ_HEART
	dw LaserFrame			;OBJ_LASER
	dw DotFrame				;OBJ_DOT
	dw PlatformUFrame		;OBJ_PLATFORM_U
	dw PlatformVFrame		;OBJ_PLATFORM_V
	dw LaserGunFrame		;OBJ_LASERGUN
	dw LaserGunFrame		;OBJ_LASER_SHOT
	dw ExplodeFrames		;OBJ_EXPLODE

;Type table: frames(2), width, height, behavior|flags, speed, anim frames,
;dead frame, patrol leg in tiles (one leg each way, 0 = does not move)
ObjTypeTable:
	dw HBJonesFrames
	db 3, 3, OBJ_B_PLAYER, $00, 1, 0, 0

	dw AppleFrames
	db 2, 2, OBJ_B_WALK | OTF_HAZARD, $50, 2, 2, 4

	dw PumpkinFrames
	db 2, 2, OBJ_B_WALK | OTF_HAZARD, $40, 3, 3, 3

	dw BananaFrames
	db 3, 4, OBJ_B_WALK | OTF_HAZARD, $60, 2, 2, 4

	dw CrabFrames
	db 3, 2, OBJ_B_WALK | OTF_HAZARD, $50, 2, 2, 4

	dw ClamChowderFrames
	db 2, 2, OBJ_B_SWIM | OTF_HAZARD, $40, 2, 0, 4

	dw OrangeFrames
	db 3, 4, OBJ_B_WALK | OTF_HAZARD, $60, 2, 2, 4

	dw GummyBearFrames
	db 2, 4, OBJ_B_WALK | OTF_HAZARD, $40, 2, 2, 3

	dw GummyWormFrames
	db 1, 4, OBJ_B_WORM | OTF_HAZARD | OTF_DESTRUCTIBLE, $60, 1, 0, 3

	dw TomatoFrames
	db 3, 4, OBJ_B_WALK | OTF_HAZARD, $60, 2, 2, 4

	dw CoinFrame
	db 1, 1, OBJ_B_ITEM | OTF_PICKUP, $00, 1, 0, 0

	dw HeartFrame
	db 1, 1, OBJ_B_ITEM | OTF_PICKUP, $00, 1, 0, 0

	dw LaserFrame
	db 1, 1, OBJ_B_ITEM | OTF_PICKUP, $00, 1, 0, 0

	dw DotFrame
	db 1, 1, OBJ_B_ITEM | OTF_PICKUP, $00, 1, 0, 0

	dw PlatformUFrame
	db 1, 1, OBJ_B_PLATFORM, $40, 1, 0, 1

	dw PlatformVFrame
	db 1, 1, OBJ_B_PLATFORM, $40, 1, 0, 1

	dw LaserGunFrame
	db 1, 1, OBJ_B_ITEM | OTF_PICKUP, $00, 1, 0, 0

	dw LaserGunFrame
	db 1, 1, OBJ_B_LASER, $00, 1, 0, 0

	dw ExplodeFrames
	db 2, 2, OBJ_B_EXPLODE, $00, 1, 0, 0

	
;Hamburger Jones tile reference/mapping for frames
HBJonesFrames:
	db $00,$01,$02		;Stand
	db $03,$04,$05
	db $06,$07,$08

	db $00,$01,$02		;Walk (1)
	db $03,$04,$05
	db $06,$09,$0A

	db $00,$01,$02		;Walk (2)
	db $03,$04,$05
	db $06,$0B,$0C

	db $0D,$01,$02		;Jump
	db $0E,$04,$05
	db $0F,$10,$11

	db $00,$01,$02		;Shoot
	db $12,$13,$14
	db $15,$07,$08

	db $00,$16,$17		;Hurt
	db $03,$04,$05
	db $06,$07,$08

	db $0D,$16,$17		;Dead
	db $0E,$04,$05
	db $0F,$10,$11

;Enemy tile reference/mapping for frames
AppleFrames:
	db TILE_APPLE+0, TILE_APPLE+1	;Walk 1
	db TILE_APPLE+2, TILE_APPLE+3
	
	db TILE_APPLE+0, TILE_APPLE+1	;Walk 2
	db TILE_APPLE+4, TILE_APPLE+5
	
	db TILE_APPLE+0, TILE_APPLE+1	;Dead
	db TILE_APPLE+6, TILE_APPLE+7

PumpkinFrames:
	db TILE_PUMPKIN+0, TILE_PUMPKIN+1	;Stand
	db TILE_PUMPKIN+2, TILE_PUMPKIN+3
	
	db TILE_PUMPKIN+0, TILE_PUMPKIN+1	;Walk 1
	db TILE_PUMPKIN+4, TILE_PUMPKIN+5
	
	db TILE_PUMPKIN+0, TILE_PUMPKIN+1	;Walk 2
	db TILE_PUMPKIN+6, TILE_PUMPKIN+7
	
	db TILE_PUMPKIN+8, TILE_PUMPKIN+9	;Dead
	db TILE_PUMPKIN+2, TILE_PUMPKIN+3

BananaFrames:
	db TILE_BANANA+0, TILE_BANANA+1, TILE_BANANA+2	;Walk 1
	db TILE_BANANA+3, TILE_BANANA+4, TILE_BANANA+5
	db TILE_BANANA+6, TILE_BANANA+7, TILE_BANANA+8
	db TILE_BANANA+9, TILE_BANANA+10, TILE_BANANA+11
	
	db TILE_BANANA+0, TILE_BANANA+1, TILE_BANANA+2	;Walk 2
	db TILE_BANANA+3, TILE_BANANA+4, TILE_BANANA+5
	db TILE_BANANA+6, TILE_BANANA+7, TILE_BANANA+8
	db TILE_BANANA+9, TILE_BANANA+12, TILE_BANANA+13
	
	db TILE_BANANA+0, TILE_BANANA+14, TILE_BANANA+15	;Dead
	db TILE_BANANA+3, TILE_BANANA+16, TILE_BANANA+5
	db TILE_BANANA+6, TILE_BANANA+7, TILE_BANANA+8
	db TILE_BANANA+9, TILE_BANANA+17, TILE_BANANA+13

CrabFrames:
	db TILE_CRAB+0, TILE_CRAB+1, TILE_CRAB+2	;Walk 1
	db TILE_CRAB+3, TILE_CRAB+4, TILE_CRAB+5

	db TILE_CRAB+0, TILE_CRAB+1, TILE_CRAB+2	;Walk 2
	db TILE_CRAB+6, TILE_CRAB+7, TILE_CRAB+8
	
	db TILE_CRAB+9, TILE_CRAB+10, TILE_CRAB+2	;Dead
	db TILE_CRAB+3, TILE_CRAB+4, TILE_CRAB+5

ClamChowderFrames:
	db TILE_CLAM+0, TILE_CLAM+1	;Swim 1
	db TILE_CLAM+2, TILE_CLAM+3
	
	db TILE_CLAM+0, TILE_CLAM+1	;Swim 2
	db TILE_CLAM+4, TILE_CLAM+5

OrangeFrames:
	db TILE_ORANGE+0, TILE_ORANGE+1, TILE_ORANGE+2	;Walk 1
	db TILE_ORANGE+3, TILE_ORANGE+4, TILE_ORANGE+5
	db TILE_ORANGE+6, TILE_ORANGE+7, TILE_ORANGE+8
	db TILE_ORANGE+9, TILE_ORANGE+10, TILE_ORANGE+11
	
	db TILE_ORANGE+0, TILE_ORANGE+1, TILE_ORANGE+2	;Walk 2
	db TILE_ORANGE+3, TILE_ORANGE+4, TILE_ORANGE+5
	db TILE_ORANGE+6, TILE_ORANGE+7, TILE_ORANGE+8
	db TILE_ORANGE+12, TILE_ORANGE+13, TILE_ORANGE+14
	
	db TILE_ORANGE+0, TILE_ORANGE+1, TILE_ORANGE+2	;Dead
	db TILE_ORANGE+3, TILE_ORANGE+15, TILE_ORANGE+16
	db TILE_ORANGE+6, TILE_ORANGE+7, TILE_ORANGE+8
	db TILE_ORANGE+12, TILE_ORANGE+17, TILE_ORANGE+18

GummyBearFrames:
	db TILE_GUMMYB+0, TILE_GUMMYB+1	;Walk 1
	db TILE_GUMMYB+2, TILE_GUMMYB+3
	db TILE_GUMMYB+4, TILE_GUMMYB+5
	db TILE_GUMMYB+6, TILE_GUMMYB+7
	
	db TILE_GUMMYB+0, TILE_GUMMYB+1	;Walk 2
	db TILE_GUMMYB+2, TILE_GUMMYB+3
	db TILE_GUMMYB+8, TILE_GUMMYB+5
	db TILE_GUMMYB+9, TILE_GUMMYB+10
	
	db TILE_GUMMYB+11, TILE_GUMMYB+12	;Dead
	db TILE_GUMMYB+13, TILE_GUMMYB+14
	db TILE_GUMMYB+8, TILE_GUMMYB+5
	db TILE_GUMMYB+9, TILE_GUMMYB+10

;The worm is a single 1x4 vertical metasprite, not four separate frames.
GummyWormFrames:
	db TILE_GUMMYW+0
	db TILE_GUMMYW+1
	db TILE_GUMMYW+2
	db TILE_GUMMYW+3

TomatoFrames:
	db TILE_TOMATO+0, TILE_TOMATO+1, TILE_TOMATO+2	;Walk 1
	db TILE_TOMATO+3, TILE_TOMATO+4, TILE_TOMATO+5
	db TILE_TOMATO+6, TILE_TOMATO+7, TILE_TOMATO+8
	db TILE_TOMATO+9, TILE_TOMATO+10, TILE_TOMATO+11
	
	db TILE_TOMATO+0, TILE_TOMATO+1, TILE_TOMATO+2	;Walk 2
	db TILE_TOMATO+3, TILE_TOMATO+4, TILE_TOMATO+5
	db TILE_TOMATO+6, TILE_TOMATO+7, TILE_TOMATO+8
	db TILE_TOMATO+9, TILE_TOMATO+12, TILE_TOMATO+13
	
	db TILE_TOMATO+0, TILE_TOMATO+16, TILE_TOMATO+2	;Dead
	db TILE_TOMATO+3, TILE_TOMATO+14, TILE_TOMATO+15
	db TILE_TOMATO+6, TILE_TOMATO+7, TILE_TOMATO+8
	db TILE_TOMATO+9, TILE_TOMATO+10, TILE_TOMATO+11
	
;Item tile reference/mapping for frames (all from same tileset)
	
CoinFrame:
	db TILE_COIN
	
HeartFrame:
	db TILE_HEART

LaserFrame:
	db TILE_LASER

DotFrame:
	db TILE_DOT

PlatformUFrame:
	db TILE_PLATU

PlatformVFrame:
	db TILE_PLATV

;Explosion animation: three 2x2 frames
ExplodeFrames:
	db TILE_EXPLODE+0, TILE_EXPLODE+1
	db TILE_EXPLODE+2, TILE_EXPLODE+3

	db TILE_EXPLODE+4, TILE_EXPLODE+5
	db TILE_EXPLODE+6, TILE_EXPLODE+7

	db TILE_EXPLODE+8, TILE_EXPLODE+9
	db TILE_EXPLODE+10, TILE_EXPLODE+11

;Laser gun projectile reference/mapping for frames
	
LaserGunFrame:
	db TILE_LASERGUN

;**********************************************************************************************
;*                               Text                                                         *
;**********************************************************************************************
;Introduction text
TextIntro1:
db "IT WAS A HAPPY DAY", 0
db "IN THE LAND OF", 0
db "FOODVILLE.", 0
db $FF
TextIntro2:
db "UNFORTUNATELY, THAT", 0
db "PEACE DID NOT LAST", 0
db "LONG.", 0
db $FF
TextIntro3:
db "THE BAD FRUIT GANG", 0
db "ARRIVED!", 0
db $FF
TextIntro4:
db "THEY WERE INFAMOUS", 0
db "FOR THEIR MISDEEDS.", 0
db $FF
TextIntro5:
db "THEY WERE BANANA,", 0
db "ORANGE, AND THEIR", 0
db "LEADER, TOMATO.", 0
db $FF
TextIntro6:
db "THIS TIME, THEY", 0
db "WANTED TO CONQUER", 0
db "THE CITY!!!", 0
db $FF
TextIntro7:
db "AND THE BEST PERSON", 0
db "TO STOP THEM WAS...", 0
db $FF
TextIntro8:
db "..HAMBURGER JONES!!!", 0
db $FF
;"You lose!" text
TextLose:
db "YOU LOSE!", 0
db $FF
;Ending text
TextEnd1:
db "THE END", 0
db $FF
TextEnd2:
db "CONGRATULATIONS!", 0
db "YOU HAVE SAVED", 0
db "FOODVILLE!", 0
db $FF
;Credits text
CreditsText:
db "CREATED AND DIRECTED", 0
db "WILL TROWBRIDGE", 0
db 0
db "GRAPHICS", 0
db "WILL TROWBRIDGE", 0
db 0
db "ORIGINAL SOUND", 0
db "PROJECT FUN SOUNDS", 0
db "SETH WEEDIN", 0
db 0
db "SOUND CONVERSION", 0
db "WILL TROWBRIDGE", 0
db 0
db "DESIGN", 0
db "WILL TROWBRIDGE", 0
db 0
db "PROGRAMMING", 0
db "WILL TROWBRIDGE", 0
db "DEEPSEEK", 0
db "CLAUDE", 0
db 0
db "PLAY TESTING", 0
db "WILL TROWBRIDGE", 0
db 0
db "ORIGINAL CONCEPT BY", 0
db "WILL TROWBRIDGE", 0
db 0
db "QUALITY ASSURANCE", 0
db "WILL TROWBRIDGE", 0
db 0
db "SPECIAL THANKS TO", 0
db "AIDAN MCINERNY", 0
db "ALL THE OTHER", 0
db "DIGIPEN TEACHERS", 0
db "REDNEX DEVELOPMENT", 0
db "ROB NORTHEN", 0
db "MARK COOKSEY", 0
db 0
db "THE END", 0
db 0
db "PRESENTED BY", 0
db 0
db 0
db 0
db "SWIFT GAMES", 0
db $FF

Intro1Tiles:
	incbin "GFX/RNC/INTRO1.GFX"							;Intro scene 1 graphics
Intro1Map:
	incbin "GFX/INTRO1.MAP"
Intro2Tiles:
	incbin "GFX/RNC/INTRO2.GFX"							;Intro scene 2 graphics
Intro2Map:
	incbin "GFX/INTRO2.MAP"

include "SOUND/AUDIO.ASM"								;Audio code and data

;**********************************************************************************************
;*                               RAM Variables                                                *
;**********************************************************************************************
;Small helpers kept out of the packed first block of ROM0
SECTION "ShotHelpers", ROM0

ShotSound:									;Play shot sound						
	push de
	push bc
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, SFX_SHOT
	call AudioROM+$24
	pop bc
	pop de
	ret

ShotRemove:
	ld a, OBJ_NONE
	ld [de], a		;de + O_TYPE
	ret

;Select ROM bank 1 and load the song in A (MUS_* constants in AUDIO.INC).
LoadMusic:
	push af
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	pop af
	call AudioROM+$06
	ret

;Intro sequence: eight scenes.  Scenes 1-2 use image 1, scene 3 is text only,
;scenes 4-6 use image 2, scene 7 is text only, and scene 8 uses the title
;character without the game title.  The story song plays from start to end.
;Start skips to the title screen at any scene.
IntroStart:
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld a, MUS_STORY
	call LoadMusic
	xor a
	ld [IntroScene], a
	ld a, $FF
	ld [IntroImage], a
.sceneLoop
	call ShowIntroScene
	ld a, 5
	ld [TimerSec], a
	ld a, 60
	ld [TimerFrames], a
.waitLoop
	call IntroSkipCheck
	jr c, .done
	call AudioFrame
	call WaitFrameTick
	ld a, [TimerFrames]
	dec a
	ld [TimerFrames], a
	jr nz, .waitLoop
	ld a, [TimerSec]
	dec a
	ld [TimerSec], a
	jr z, .nextScene
	ld a, 60
	ld [TimerFrames], a
	jr .waitLoop
.nextScene
	ld a, [IntroScene]
	inc a
	cp 8
	jr z, .done
	ld [IntroScene], a
	jr .sceneLoop
.done
	jp Title

;Carry set if Start was just pressed (once per press).
IntroSkipCheck:
	ld a, %00010000
	ldh [rJOYP], a
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	ldh a, [rJOYP]
	cpl
	and %00001111
	ld [CurInputB], a
	and JOYP_START
	jr z, .released
	ld a, [StartPrev]
	or a
	jr nz, .noSkip
	ld a, 1
	ld [StartPrev], a
	scf
	ret
.noSkip
	and a
	ret
.released
	xor a
	ld [StartPrev], a
	and a
	ret

;Draw the intro scene in IntroScene (0-7).  If the image is the same as
;the previous scene, keep it on screen and change only the text.
ShowIntroScene:
	ld a, [IntroScene]
	cp 2
	jr z, .typeBlank
	cp 6
	jr z, .typeBlank
	cp 7
	jr z, .typeChar
	cp 3
	jr c, .typeImage1
	ld a, 1							;Image 2
	jr .haveType
.typeImage1
	xor a							;Image 1
	jr .haveType
.typeBlank
	ld a, 2
	jr .haveType
.typeChar
	ld a, 3
.haveType
	ld b, a
	ld a, [IntroImage]
	cp b
	jp z, .sameImage
	ld a, b
	ld [IntroImage], a
	;New image: turn the LCD off while the tiles and map load
	ld a, [rLCDC]
	and %01111111
	ld [rLCDC], a
	nop
	xor a
	ld [rSCX], a
	ld [rSCY], a
	ld a, %11100100
	ld [rBGP], a
	ld a, [IntroImage]
	cp 0
	jr z, .image1
	cp 1
	jr z, .image2
	cp 2
	jr z, .noImage
	jr .titleChar
.image2
	ld hl, Intro2Tiles
	ld de, $8000
	call Unpack
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ld a, 12
	ld [CopyNum], a
	ld hl, $9800
	ld de, Intro2Map
	ld b, 14
	ld c, 20
	call CopyMap
	ld a, 14
	jr .newText
.image1
	ld hl, Intro1Tiles
	ld de, $8000
	call Unpack
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ld a, 12
	ld [CopyNum], a
	ld hl, $9800
	ld de, Intro1Map
	ld b, 14
	ld c, 20
	call CopyMap
	ld a, 14
	jr .newText
.noImage
	xor a
	ld hl, $8000					;Tile 0 is plain white
	ld b, 16
.blankTile
	ld [hli], a
	dec b
	jr nz, .blankTile
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ld a, 8
	jr .newText
.titleChar
	ld hl, TitleTiles
	ld de, $8000
	call Unpack
	ld hl, $9800
	ld bc, $9FFF - $9800
	call Clear
	ld a, 12
	ld [CopyNum], a
	ld hl, $9880					;Row 4: character only, no game title
	ld de, TitleMap + 4 * 20
	ld b, 10
	ld c, 20
	call CopyMap
	xor a							;Text at the top row
.newText
	;A = starting text row.  Load the font, write the text, screen on.
	push af
	ld hl, $8A00
	ld de, FontTiles
	ld bc, FontTilesEnd - FontTiles
	call CopyFont
	pop af
	call DrawIntroText
	ld a, %10010001					;LCD on, BG on, tiles $8000, sprites off
	ld [rLCDC], a
	ret
.sameImage
	;Same image: keep the LCD on and redraw only the text.  Render the
	;new text into a RAM buffer, then copy it to the map in VBlank pieces.
	ld a, [IntroImage]
	cp 2
	jr z, .sameBlank
	cp 3
	jr z, .sameTop
	ld a, 14
	jr .sameRow
.sameBlank
	ld a, 8
	jr .sameRow
.sameTop
	xor a
.sameRow
	;A = text row.  Clear the 3-row text buffer.
	push af
	ld hl, LevelBuf + 1
	ld b, 96
.clearBuf
	xor a
	ld [hli], a
	dec b
	jr nz, .clearBuf
	pop af
	;Compute the map row offset and draw the new text into the buffer
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	push hl							;Save row offset (tiles)
	ld hl, LevelBuf + 1
	call DrawIntroTextAtHL
	pop de							;DE = map row offset
	ld hl, $9800
	add hl, de						;HL = map text address
	ld d, h
	ld e, l							;DE = map text address
	ld hl, LevelBuf + 1
	ld c, 6							;6 pieces of 16 tiles = 96 tiles
.copyPiece
	call WaitFrameTick
	ld b, 16
.copyByte
	ld a, [hli]
	ld [de], a
	inc de
	dec b
	jr nz, .copyByte
	dec c
	jr nz, .copyPiece
	ret

;A = starting tile row.  Draw the current scene's text on the map.
DrawIntroText:
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	ld de, $9800
	add hl, de
;HL = destination.  Draw the current scene's text there.
DrawIntroTextAtHL:
	push hl
	ld a, [IntroScene]
	add a
	ld e, a
	ld d, 0
	ld hl, IntroTextTable
	add hl, de
	ld a, [hli]
	ld e, a
	ld a, [hl]
	ld d, a
	pop hl
	call CopyTextIntro
	ret

IntroTextTable:
	dw TextIntro1, TextIntro2, TextIntro3, TextIntro4
	dw TextIntro5, TextIntro6, TextIntro7, TextIntro8

;Credits: scroll the credits text up the screen after the ending screen.
;The font is the one the ending screen loaded at $8300 (space tile $30).
;When the text has passed, it goes to the title screen.
Credits:
	ld a, [rLCDC]
	and %01111111
	ld [rLCDC], a
	nop
	xor a
	ld [rSCX], a
	ld [rSCY], a
	ld a, %11100100
	ld [rBGP], a
	ld a, 1
	ld [CurBank], a
	;call SwitchBank
	ld hl, $8300
	ld de, FontTiles
	ld bc, FontTilesEnd - FontTiles
	call CopyFont
	ld hl, $9800
	ld bc, $9FFF - $9800
	call ClearSpace
	ld a, LOW(CreditsText)
	ld [CreditsPtr], a
	ld a, HIGH(CreditsText)
	ld [CreditsPtr + 1], a
	xor a
	ld [CreditsScroll], a
	ld [CreditsTimer], a
	ld [CreditsRows], a
	ld [rSCY], a
	;First 14 lines go in rows 18-31 (below the screen at the start)
	ld hl, $9800 + 18 * 32
	ld b, 14
.preload
	push bc
	call CreditsDrawRow
	pop bc
	dec b
	jr nz, .preload
	ld a, %10010001
	ld [rLCDC], a
	ld a, MUS_CREDITS
	call LoadMusic
.loop
	call AudioFrame
	call WaitFrameTick
	ld a, [CreditsTimer]
	inc a
	ld [CreditsTimer], a
	cp 3
	jr nz, .loop
	xor a
	ld [CreditsTimer], a
	ld a, [CreditsScroll]
	inc a
	ld [CreditsScroll], a
	ld [rSCY], a
	and 7
	jr nz, .loop
	;A row crossed the top: fill the row that is now free
	ld a, [CreditsRows]
	inc a
	ld [CreditsRows], a
	cp 64
	jr z, .done
	dec a
	and 31
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	ld de, $9800
	add hl, de
	call CreditsDrawRow
	jr .loop
.done
	jp Title

;Draw one 32-tile credits row at HL from CreditsText and advance its pointer.
;A 0 ends a line (a blank line is just 0) and $FF ends the credits.
CreditsDrawRow:
	ld a, [CreditsPtr]
	ld e, a
	ld a, [CreditsPtr + 1]
	ld d, a
	ld b, 32
.col
	ld a, [de]
	cp $FF
	jr z, .endList
	or a
	jr z, .endLine
	inc de
	add a, $10
	ld [hli], a
	dec b
	jr nz, .col
.skipLine
	ld a, [de]
	inc de
	or a
	jr nz, .skipLine
	jr .storeOnly
.endLine
	inc de
.storeOnly
	ld a, e
	ld [CreditsPtr], a
	ld a, d
	ld [CreditsPtr + 1], a
	ld a, b
	or a
	ret z
	ld a, $30
.pad
	ld [hli], a
	dec b
	jr nz, .pad
	ret
.endList
	ld a, $30
.endPad
	ld [hli], a
	dec b
	jr nz, .endPad
	ret

;Carry set while MaxShots projectiles are already in flight.  Three at once
;keeps the object loop short, like a Mega Man game.
CountShots:
	ld hl, Objects
	ld b, OBJ_COUNT
	ld c, 0
.loop
	ld a, [hl]
	cp OBJ_LASER_SHOT
	jr nz, .next
	inc c
	ld a, c
	cp MaxShots
	jr nc, .full
.next
	push bc
	ld bc, O_SIZE
	add hl, bc
	pop bc
	dec b
	jr nz, .loop
	and a							;Fewer than MaxShots: clear carry
	ret
.full
	scf
	ret

;Draw the hearts and the coins in the bottom window row.
;Runs in VBlank, so the window map can be written directly.
UpdateHUD:
	ld hl, HUD_MAP + 12
	ld a, HUD_TILE_HEART
	ld [hli], a
	ld a, [Hearts]
	add HUD_TILE_DIGIT0
	ld [hli], a
	inc hl							;One blank tile between the two groups
	ld a, HUD_TILE_COIN
	ld [hli], a
	;Split Score into hundreds (C), tens (B) and ones (D)
	ld a, [Score]
	ld c, 0
.hundreds
	cp 100
	jr c, .tens
	sub 100
	inc c
	jr .hundreds
.tens
	ld b, 0
.tensLoop
	cp 10
	jr c, .ones
	sub 10
	inc b
	jr .tensLoop
.ones
	ld d, a
	;Hundreds stay blank until the score reaches 100
	ld a, c
	or a
	jr z, .noHundreds
	add HUD_TILE_DIGIT0
	jr .putHundreds
.noHundreds
	ld a, HUD_TILE_BLANK
.putHundreds
	ld [hli], a
	;Tens stay blank only while the score is below 10
	ld a, b
	or c
	jr z, .noTens
	ld a, b
	add HUD_TILE_DIGIT0
	jr .putTens
.noTens
	ld a, HUD_TILE_BLANK
.putTens
	ld [hli], a
	ld a, d
	add HUD_TILE_DIGIT0
	ld [hl], a
	ret

;Level 1 enemies: apple, pumpkin and banana (levels 1-1 to 1-3).
;Each world writes the same tile block, so the previous world's art is gone.
InitLevel1EnemyGFX:
	ld hl, $8000 + TILE_APPLE * 16
	ld de, AppleTiles
	ld bc, AppleTilesEnd - AppleTiles
	call Copy
	ld hl, $8000 + TILE_PUMPKIN * 16
	ld de, PumpkinTiles
	ld bc, PumpkinTilesEnd - PumpkinTiles
	call Copy
	ld hl, $8000 + TILE_BANANA * 16
	ld de, BananaTiles
	ld bc, BananaTilesEnd - BananaTiles
	call Copy
	ret

;Level 2 enemies: crab, clam chowder and orange (levels 2-1 and 2-2)
InitLevel2EnemyGFX:
	ld hl, $8000 + TILE_CRAB * 16
	ld de, CrabTiles
	ld bc, CrabTilesEnd - CrabTiles
	call Copy
	ld hl, $8000 + TILE_CLAM * 16
	ld de, ClamChowderTiles
	ld bc, ClamChowderTilesEnd - ClamChowderTiles
	call Copy
	ld hl, $8000 + TILE_ORANGE * 16
	ld de, OrangeTiles
	ld bc, OrangeTilesEnd - OrangeTiles
	call Copy
	ret

;Level 3 enemies: gummy bear, gummy worm and tomato (levels 3-1 and 3-2)
InitLevel3EnemyGFX:
	ld hl, $8000 + TILE_GUMMYB * 16
	ld de, GummyBearTiles
	ld bc, GummyBearTilesEnd - GummyBearTiles
	call Copy
	ld hl, $8000 + TILE_GUMMYW * 16
	ld de, GummyWormTiles
	ld bc, GummyWormTilesEnd - GummyWormTiles
	call Copy
	ld hl, $8000 + TILE_TOMATO * 16
	ld de, TomatoTiles
	ld bc, TomatoTilesEnd - TomatoTiles
	call Copy
	ret

;Carry set if DE's object is inside the visible screen
ObjOnScreen:
	push bc
	inc de
	inc de
	ld a, [de]		;de + O_X
	ld h, a
	inc de
	ld a, [de]		;de + O_X + 1
	ld l, a
	dec de
	dec de
	dec de
	ld a, [CameraX]
	ld c, a
	ld a, [CameraX + 1]
	ld b, a
	ld a, l
	sub c
	ld l, a
	ld a, h
	sbc b
	ld h, a
	or a
	jr nz, .off				;Behind the screen or more than 256 px ahead
	ld a, l
	cp 176
	jr nc, .off
	scf
	jr .done
.off
	and a
.done
	pop bc
	ret


;Arrow platforms are solid like ground and walls.  The player's box and each
;platform's box are compared in pixels, and he is pushed out along the axis
;he overlaps least.  One platform is resolved per frame.
ResolvePlayerPlatforms:
	ld a, [PlayerY]
	bit 7, a
	ret nz							;No platforms above the top of the screen
	;Player box: X biased by the camera so the low bytes compare correctly
	ld a, [CameraX]
	ld c, a
	ld a, [PlayerX+1]
	sub c
	add 32
	ld b, a
	add ColOffL
	ld [PlatPL], a
	ld a, b
	add ColOffR
	ld [PlatPR], a
	ld a, [PlayerY+1]
	ld [PlatPT], a
	add ColOffB
	ld [PlatPB], a

	ld de, Objects
	ld b, OBJ_COUNT
.Loop
	ld a, [de]		;de + O_TYPE
	cp OBJ_NONE
	jr z, .Next
	push bc
	call CheckPlayerPlatform
	pop bc
	ret c						;Resolved: leave the rest for next frame
.Next
	ld a, e
	add O_SIZE
	ld e, a
	jr nc, .NoCarry
	inc d
.NoCarry
	dec b
	jr nz, .Loop
	ret

;DE = object.  Carry set if the player was pushed out of this platform.
CheckPlayerPlatform:
	push bc
	push de
	ld a, [de]
	call GetObjEntry
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld a, [hl]		;hl + OT_BEHAV
	pop hl
	and %00001111
	cp OBJ_B_PLATFORM
	jp nz, .NoHit
	;Platform box (the arrow platforms are one tile across)
	inc de
	inc de
	inc de
	ld a, [de]		;de + O_X + 1
	dec de
	dec de
	dec de
	ld c, a
	ld a, [CameraX]
	ld b, a
	ld a, c
	sub b
	add 32
	ld [PlatBL], a
	add 7
	ld [PlatBR], a
	push hl
	ld hl, O_Y + 1
	add hl, de
	ld a, [hl]		;de + O_Y + 1
	pop hl
	ld [PlatBT], a
	add 7
	ld [PlatBB], a
	;Horizontal overlap?
	ld a, [PlatPR]
	ld c, a
	ld a, [PlatBL]
	sub c
	jr z, .CheckRight
	jr c, .CheckRight
	jp .NoHit
.CheckRight
	ld a, [PlatBR]
	ld c, a
	ld a, [PlatPL]
	sub c
	jr z, .CheckTop
	jr c, .CheckTop
	jp .NoHit
.CheckTop
	ld a, [PlatPB]
	ld c, a
	ld a, [PlatBT]
	sub c
	jr z, .CheckBottom
	jr c, .CheckBottom
	;His feet are above the platform.  Standing on it when only a pixel or
	;two separate them, so riding it never flickers between fall and stand
	cp 4
	jp nc, .NoHit
	ld a, [PlayerVelY]
	bit 7, a
	jp nz, .NoHit				;Rising away from it
	ld a, [PlatBT]
	sub ColOffB + 1
	jp c, .TopEdge				;Platform at the very top of the stage
	ld [PlayerY+1], a
	xor a
	ld [PlayerY], a
	jp .StopFall
.CheckBottom
	ld a, [PlatBB]
	ld c, a
	ld a, [PlatPT]
	sub c
	jr z, .Overlap
	jr c, .Overlap
	jp .NoHit
.Overlap
	;OverlapX = min(pR,bR) - max(pL,bL) + 1
	ld a, [PlatPR]
	ld c, a
	ld a, [PlatBR]
	cp c
	jr c, .MinR
	ld a, c
.MinR
	ld c, a
	ld a, [PlatPL]
	ld b, a
	ld a, [PlatBL]
	cp b
	jr nc, .MaxL
	ld a, b
.MaxL
	ld b, a
	ld a, c
	sub b
	inc a
	ld [PlatOvX], a
	;OverlapY = min(pB,bB) - max(pT,bT) + 1
	ld a, [PlatPB]
	ld b, a
	ld a, [PlatBB]
	cp b
	jr c, .MinB
	ld a, b
.MinB
	ld c, a
	ld a, [PlatPT]
	ld b, a
	ld a, [PlatBT]
	cp b
	jr nc, .MaxT
	ld a, b
.MaxT
	ld b, a
	ld a, c
	sub b
	inc a
	;A = overlapY
	ld c, a
	ld a, [PlatOvX]
	cp c
	jr nc, .Vertical			;Wider than tall: push vertically
	;Horizontal push
	ld a, [CameraX]
	ld c, a
	ld a, [PlayerX+1]
	sub c
	add 32 + 11				;His centre
	ld c, a
	ld a, [PlatBL]
	add 3					;Platform centre
	cp c
	jr c, .PushRight
	;Push him to the left of the platform
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l		;de + O_X + 1
	ld a, [hl]
	sub ColOffR + 1
	ld [PlayerX+1], a
	res 0, l		;de + O_X
	ld a, [hl]
	sbc 0
	ld [PlayerX], a
	pop hl
	bit 7, a
	jr z, .ClampDone
	xor a
	ld [PlayerX], a
	ld [PlayerX+1], a
.ClampDone
	xor a
	ld [PlayerXFrac], a
	scf
	jr .Done
.PushRight
	push hl
	ld h, d
	ld l, e
	set 0, l
	set 1, l		;de + O_X + 1
	ld a, [hl]
	add 8 - ColOffL
	ld [PlayerX+1], a
	res 0, l		;de + O_X
	ld a, [hl]
	adc 0
	ld [PlayerX], a
	pop hl
	xor a
	ld [PlayerXFrac], a
	scf
	jr .Done
.Vertical
	ld a, [PlatPT]
	add 11					;His centre
	ld c, a
	ld a, [PlatBT]
	add 3					;Platform centre
	cp c
	jr c, .PushDown				;Platform is above him: bonk
	;Platform is below him: land on top
	ld a, [PlatBT]
	sub ColOffB + 1
	jr c, .TopEdge
	ld [PlayerY+1], a
	xor a
	ld [PlayerY], a
	jr .StopFall
.TopEdge
	xor a
	ld [PlayerY], a
	ld [PlayerY+1], a
.StopFall
	xor a
	ld [PlayerYFrac], a
	ld [PlayerVelY], a
	ld [PlayerVelY+1], a
	ld a, 1
	ld [PlayerGround], a
	scf
	jr .Done
.PushDown
	;Bonk: drop him below the platform
	ld a, [PlatBB]
	inc a
	ld [PlayerY+1], a
	xor a
	ld [PlayerY], a
	ld [PlayerYFrac], a
	ld [PlayerVelY], a
	ld [PlayerVelY+1], a
	scf
	jr .Done
.NoHit
	and a
.Done
	pop de
	pop bc
	ret


SECTION "Variables", WRAM0[MainRAM]

TimerSec: 					ds 1
TimerFrames:				ds 1
CopyNum:					ds 1
CurInputA: 					ds 1						;D-PAD input
CurInputB: 					ds 1						;Other button input
StartPrev:					ds 1
PlayerX:					ds 2
PlayerXFrac:				ds 1						;Sub-pixel X
PlayerY:					ds 2
PlayerYFrac:				ds 1						;Sub-pixel Y
PlayerAnim:					ds 1
PlayerSpeed:				ds 2						;Pixels per frame
PlayerVelY:					ds 2						;8.8 vertical speed (signed)
PlayerGround:				ds 1						;1 = standing on solid ground
JumpPrev:					ds 1						;A button edge state
PlayerColL:					ds 1						;Collision box left tile
PlayerColR:					ds 1						;Collision box right tile
PlayerRowT:					ds 1						;Collision box top tile
PlayerRowB:					ds 1						;Collision box bottom tile
PlayerMaxX:					ds 2						;Low byte first
PlayerMaxY:					ds 2						;Low byte first
AnimTimer:					ds 1
Enemy1SpeedX:				ds 2
Enemy2SpeedX:				ds 2
Enemy3SpeedX:				ds 2
Enemy1SpeedY:				ds 2
Enemy2SpeedY:				ds 2
Enemy3SpeedY:				ds 2
Enemy1X:					ds 2
Enemy2X:					ds 2
Enemy3X:					ds 2
Enemy1Y:					ds 2
Enemy2Y:					ds 2
Enemy3Y:					ds 2
EnemyCount:					ds 1
CollWSize:					ds 1
CollHSize:					ds 1
CollWTest:					ds 1
CollHTest:					ds 1
TempObjRAM:					ds 8
TempStartOAM:				ds 1
TempW:						ds 1
TempH:						ds 1
TempBaseX:					ds 1
TempBaseY:					ds 1
TempFrame:					ds 1
TempObjID:					ds 1
TempFlip:					ds 1
XFlip:						ds 1
YFlip:						ds 1
TempTilesCnt:				ds 1
TempTX:						ds 1
TempTY:						ds 1
TempEffTX:					ds 1
TempEffTY:					ds 1
TempTile:					ds 1
TempTileID:					ds 1
FramePtrLo:					ds 1						;Frame tile list (ExpandObjToShadow)
FramePtrHi:					ds 1
TempX:						ds 1
TempY:						ds 1
TempPosX:					ds 2
TempPosY:					ds 2
TempSpeedX:					ds 2
TempSpeedY:					ds 2
ObjIndex:					ds 1						;Object render loop
OAMCursor:					ds 1						;Next free OAM entry
ObjW:						ds 1						;Current object width (tiles)
ObjH:						ds 1						;Current object height (tiles)
ObjColL:					ds 1
ObjColR:					ds 1
ObjRowT:					ds 1
ObjRowB:					ds 1
ObjSpawnY:					ds 1
ObjSpawnFlags:				ds 1
ObjSpeedTmp:				ds 1
ObjBehavTmp:				ds 1
ObjSpawnType:				ds 1						;Record being offered to a slot
ObjSpawnX:					ds 1
ObjSpawnRec:				ds 1						;Its index in the placement list
ObjListBase:				ds 2						;This level's placement list
ObjListPtr:					ds 2						;Next record the scanner reads
ObjRecIdx:					ds 1						;Index of that record
ObjRecCount:				ds 1						;Records in the list

RowPtrs:					ds 36						;18 row start pointers
Hearts:						ds 1						;0..MaxHearts
Score:						ds 1						;One per coin
InvulnTimer:				ds 1						;Frames of hurt-frame invincibility
ShootTimer:					ds 1						;Frames left showing the shoot frame
ShotPrev:					ds 1						;B button edge state
PlayerState:				ds 1						;0 = normal, 1 = dying
PauseFlag:					ds 1
BoomX:						ds 2						;Where the last explosion happened
BoomY:						ds 1
ShotCol:					ds 1						;projectile's tile, for enemy hits
ShotRow:					ds 1
ShotXL:						ds 1						;projectile's pixel X, for the quick hit test
ShotColPrev:				ds 1						;Last column the projectile looked for targets in
PlatPL:						ds 1						;Player/platform boxes (pixels)
PlatPR:						ds 1
PlatPT:						ds 1
PlatPB:						ds 1
PlatBL:						ds 1
PlatBR:						ds 1
PlatBT:						ds 1
PlatBB:						ds 1
PlatOvX:					ds 1
PlatOvY:					ds 1
Coins:						ds 1
Status:						ds 1						;Bit 7 = "got laser"
LevelNum:					ds 1
CurBank: 					ds 1						;Bank number
IntroScene:					ds 1						;Current intro scene (0-7)
IntroImage:					ds 1						;Image drawn for the current scene
CreditsPtr:					ds 2						;Next credits line in CreditsText
CreditsScroll:				ds 1						;Credits scroll (SCY)
CreditsTimer:				ds 1						;Frame divider for the scroll
CreditsRows:				ds 1						;Rows that have scrolled off the top

;One bit per placement record: set once the record has been taken (item
;collected, enemy killed) so the streamer never spawns it again.
SECTION "Object Records", WRAM0[$C1A0]
ObjSpentMap:
	ds OBJ_REC_MAX / 8

SECTION "OAM Variables", WRAM0[OAMRAM]
ds OAMSize

SECTION "Object Array", WRAM0[$CF00]
Objects:
ds OBJ_COUNT * O_SIZE
ASSERT (Objects % O_SIZE) == 0 && (O_SIZE & (O_SIZE - 1)) == 0, "object field code needs 16-byte-aligned slots"

SECTION "Object Sprite Variables", WRAM0[ObjRAM]
ds 100

SECTION "LevelVars", WRAM0[$C400]
CameraX:					ds 2						;Pixel scroll
CameraMaxX:					ds 2						;Low byte first
CameraTile:					ds 1
LevelW:						ds 1						;Level width
LevelH:						ds 1						;Level height (always 18)
CollTable:					ds 2						;Pointer to this level's collision list
ColPending:					ds 1
ColVRAM:					ds 1
RLECount:					ds 1
RLEValue:					ds 1
ColBuf:						ds 18						;Height of GB screen
LevelBuf:					ds 2754						;153*18, row-major (largest level)
ASSERT ((LevelBuf + 1) & 31) == 0, "intro text buffer must be row-aligned"

SECTION "OAM DMA", HRAM
hOAMDMA:
  ds DMARoutineEnd - DMARoutine ; Reserve space to copy the routine to