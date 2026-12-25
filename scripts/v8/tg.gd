## v8 table games: a common shape so every recreated game plugs into the same hall, panel, props and spectator replay.
## Each engine is a script of static functions:
##   create(names, seed) -> st   (st.n, st.over, st.players[i].name)
##   turn(st) -> Array of seats to act now (several = sealed, simultaneous choices)
##   moves(st, i) -> Array of {id, parts:[String]}   (parts make a click-tree: piece, then square, then wall)
##   apply(st, {seat: id}) -> Array of narration lines
##   bot(st, i) -> id   (the Genius player: deterministic)
##   ranking(st) -> [{i, name, score}]
##   board(st, me) -> {"cells": [{x, z, w, d, h, col, txt, act}], "info": [String]}
##   seat_info(st, i) -> String ; TITLE, INTRO, RULES
extends RefCounted
const ENG := {
	"lowest": preload("res://scripts/v8/lowest.gd"),
	"breath": preload("res://scripts/v8/breath.gd"),
	"fence": preload("res://scripts/v8/fence.gd"),
	"morris": preload("res://scripts/v8/morris.gd"),
	"tigers": preload("res://scripts/v8/tigers.gd"),
	"hidden5": preload("res://scripts/v8/hidden5.gd"),
	"target20": preload("res://scripts/v8/target20.gd"),
	"squares": preload("res://scripts/v8/squares.gd"),
	"colours": preload("res://scripts/v8/colours.gd"),
	"snipe": preload("res://scripts/v8/snipe.gd"),
	"hunt": preload("res://scripts/v8/hunt.gd"),
	"knight": preload("res://scripts/v8/knight.gd"),
	"dice": preload("res://scripts/v8/dice.gd"),
	"lowcol": preload("res://scripts/v8/lowcol.gd"),
	"outbreak": preload("res://scripts/v8/outbreak.gd"),
	"patrol": preload("res://scripts/v8/patrol.gd"),
	"paths": preload("res://scripts/v8/paths.gd"),
	"monster": preload("res://scripts/v8/night.gd"),
	"arrow": preload("res://scripts/v8/arrow.gd"),
	"garden": preload("res://scripts/v8/garden.gd"),
	"turf": preload("res://scripts/v8/turf.gd"),
	"hrace": preload("res://scripts/v8/hrace.gd"),
	"line4": preload("res://scripts/v8/line4.gd"),
	"hexagon": preload("res://scripts/v8/hexagon.gd"),
	"bigsmall": preload("res://scripts/v8/bigsmall.gd"),
	"qtruth": preload("res://scripts/v8/qtruth.gd"),
	"gem": preload("res://scripts/v8/gem.gd"),
	"either": preload("res://scripts/v8/either.gd"),
	"market": preload("res://scripts/v8/market.gd"),
	"bid": preload("res://scripts/v8/bid.gd"),
	"hword": preload("res://scripts/v8/hword.gd"),
	"hitstay": preload("res://scripts/v8/hitstay.gd"),
	"heavy13": preload("res://scripts/v8/heavy13.gd"),
	"roulette": preload("res://scripts/v8/roulette.gd"),
	"piggy": preload("res://scripts/v8/piggy.gd"),
	"wallgo": preload("res://scripts/v8/wallgo.gd"),
	"tower": preload("res://scripts/v8/tower.gd"),
	"gradation": preload("res://scripts/v8/gradation.gd"),
	"scode": preload("res://scripts/v8/scode.gd"),
	"pgomoku": preload("res://scripts/v8/pgomoku.gd"),
}
static func E(kind: String): return ENG[kind]
static func has(kind: String) -> bool: return ENG.has(kind)

## seat-neutral tie order for a match: a rotation set by the seed, never by seat number
static func rot(st: Dictionary, i: int) -> int:
	return posmod(i + int(st.get("rot", 0)), int(st.n))
static func rank_rows(st: Dictionary, sc: Array) -> Array:
	var idx: Array = range(int(st.n))
	idx.sort_custom(func(a, b):
		if absf(float(sc[a]) - float(sc[b])) > 0.001: return float(sc[a]) > float(sc[b])
		return rot(st, a) < rot(st, b))
	var rows: Array = []
	for i in idx: rows.append({"i": i, "name": st.players[i].name, "score": sc[i]})
	return rows
## split seats into tables of at most k, seat-neutral (by the rotation)
static func tables(st: Dictionary, k: int) -> Array:
	var order: Array = range(int(st.n))
	order.sort_custom(func(a, b): return rot(st, a) < rot(st, b))
	var nt: int = int(ceil(float(order.size()) / float(k)))
	var T: Array = []
	for t in nt: T.append([])
	for j in order.size(): T[j % nt].append(order[j])
	return T

## match prize by rank: 1st +3, 2nd +2, 3rd +1 (six or more players), bottom quarter -1
static func payout_rows(R: Array, n: int) -> Dictionary:
	var bottom := maxi(1, int(ceil(n / 4.0)))
	var d := {}
	for k in R.size():
		var v := 0
		if k == 0: v = 3
		elif k == 1: v = 2
		elif k == 2 and n >= 6: v = 1
		if k >= n - bottom and k > 0: v = -1
		d[R[k].i] = v
	return {"rows": R, "delta": d}
