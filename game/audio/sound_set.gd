class_name SoundSet
extends Resource
## All sounds of the game, so that they can be replaced without touching code. Every sound is played as loud as
## it is in its file (0 dB), with two exceptions set in `GameAudio`: an enemy engine that stands for two tanks gets +2 dB,
## for three or more +3 dB, and the second explosion of a grenade is played at -4 dB.

@export_group("Music")
## A seamless loop.
@export var menu: AudioStream
@export var stage_start: AudioStream
@export var victory: AudioStream
## Instead of `victory` after the last stage: the music of the ceremony, with accents at 0, 2, 4 and 8.5 s.
@export var campaign_won: AudioStream
@export var defeat: AudioStream
## Instead of `defeat` when the base is destroyed, but has lives left.
@export var base_lost: AudioStream

@export_group("Ceremony")
## One file for the whole ceremony, started together with `campaign_won`. Bursts at 4, 5.2, 6.4, 7.4 and 8.5 s, the
## last one opens the finale, which goes on until 9.3 s.
@export var ceremony_fireworks: AudioStream

## Seamless loops.
@export_group("Engines")
@export var engine_player_idle: AudioStream
@export var engine_player_drive: AudioStream
## Basic and rapid-fire.
@export var engine_enemy: AudioStream
@export var engine_enemy_fast: AudioStream
@export var engine_enemy_armored: AudioStream

@export_group("Tanks")
@export var player_spawn: SoundEffect
@export var enemy_spawn: SoundEffect
@export var ice_slide: SoundEffect
@export var explosion_player: SoundEffect
@export var explosion_enemy: SoundEffect

@export_group("Shots and hits")
@export var shot_player: SoundEffect
## From the first star on.
@export var shot_player_fast: SoundEffect
@export var shot_enemy: SoundEffect
@export var hit_brick: SoundEffect
@export var hit_steel: SoundEffect
@export var hit_border: SoundEffect
@export var hit_bullets: SoundEffect
## The tank is damaged, but survives: an armored enemy or a player who loses a star.
@export var hit_armor: SoundEffect
## The tank cannot be harmed.
@export var hit_protection: SoundEffect
@export var explosion_base: SoundEffect

@export_group("Bonuses")
@export var bonus_spawn: SoundEffect
## Together with the sound of the bonus.
@export var bonus_taken: SoundEffect
@export var bonus_star: SoundEffect
@export var bonus_grenade: SoundEffect
@export var bonus_clock: SoundEffect
@export var bonus_shovel: SoundEffect
@export var bonus_tank: SoundEffect
@export var bonus_helmet: SoundEffect
## An enemy took the bonus, whatever its kind. Instead of the sounds above.
@export var bonus_lost: SoundEffect
@export var life_gained: SoundEffect
## A player who is out takes a spare life of the partner.
@export var life_taken: SoundEffect
## The enemies, or the players, are about to move again.
@export var freeze_end: SoundEffect
## The steel wall around the base is about to turn into brick, or a missing one to come back.
@export var wall_warning: SoundEffect

@export_group("Interface")
@export var pause: AudioStream
@export var resume: AudioStream


func bonus(type: Bonus.Type) -> SoundEffect:
	match type:
		Bonus.Type.GRENADE: return bonus_grenade
		Bonus.Type.CLOCK: return bonus_clock
		Bonus.Type.SHOVEL: return bonus_shovel
		Bonus.Type.TANK: return bonus_tank
		Bonus.Type.HELMET: return bonus_helmet
	return bonus_star


func enemy_engine(type: Tank.EnemyType) -> AudioStream:
	match type:
		Tank.EnemyType.FAST: return engine_enemy_fast
		Tank.EnemyType.ARMORED: return engine_enemy_armored
	return engine_enemy
