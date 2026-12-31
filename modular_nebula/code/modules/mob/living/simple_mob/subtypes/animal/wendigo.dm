/mob/living/simple_mob/creature/wendigo
	name = "???"
	desc = "Something that should not be."
	icon = 'modular_nebula/icons/mob/wendigo.dmi'
	icon_state = "wendigo"
	icon_living = "wendigo"
	icon_dead = "wendigo_dead"
	pixel_x = -16
	default_pixel_x = -16
	maxHealth = 1200
	health = 1200
	melee_damage_lower = 25
	melee_damage_upper = 30
	attacktext = list("slashed", "clawed")
	speak_emote = list("screeches")
	movement_cooldown = 0
	ai_holder_type = /datum/ai_holder/simple_mob/melee/wendigo
	movement_sound = "heavystep" // heavy1/heavy2, see get_sfx

	armor = list(melee = 25, bullet = 50, laser = 25, energy = 0, bomb = 100, bio = 100, rad = 100)
	taser_kill = FALSE // tasers don't stun or hurt it
	status_flags = CANPUSH // can't be stunned, weakened or paralysed

	vore_active = TRUE
	vore_escape_chance = 3 // most vore mobs use 5-10, this one is meant to be a nightmare to get out of
	vore_escape_chance_absorbed = 5
	vore_stomach_name = "Stomach"
	vore_stomach_flavor = "WRITE YOUR DESCRIPTION HERE"

/mob/living/simple_mob/creature/wendigo/Initialize(mapload)
	. = ..()
	RemoveElement(/datum/element/footstep, FOOTSTEP_MOB_SHOE, 1, -6) // drop the generic shoe steps, we make our own

	// The wendigo's brain: a normal melee AI that screeches when it spots prey
/datum/ai_holder/simple_mob/melee/wendigo
	COOLDOWN_DECLARE(screech_cooldown)   // a timer so it doesn't scream nonstop

/datum/ai_holder/simple_mob/melee/wendigo/give_target(new_target, urgent = FALSE)
	. = ..()                             // do everything the normal AI does first
	if(. && COOLDOWN_FINISHED(src, screech_cooldown))
		playsound(holder, 'modular_outpost/sound/effects/wendigohowl.ogg', 100, TRUE)
		COOLDOWN_START(src, screech_cooldown, 10 SECONDS)

// Intent abilities, used when a player clicks on a mob while adjacent.
// Help and Grab keep the normal simple mob behaviour (Grab is the generic intent for eating mobs). Status effects tick down once per
// Life() call, which is every 2 seconds, so a number of seconds is converted with WENDIGO_STATUS_TICK.
#define WENDIGO_STATUS_TICK (2 SECONDS)
#define WENDIGO_DISARM_STUN (5 SECONDS)
#define WENDIGO_GRAB_HOLD (1 SECONDS)
#define WENDIGO_LAUNCH_RANGE 7
#define WENDIGO_LAUNCH_SPEED 3
#define WENDIGO_LAUNCH_DAMAGE 15
#define WENDIGO_LAUNCH_STUN (2 SECONDS)

/mob/living/simple_mob/creature/wendigo
	/// True while we are holding someone before launching them
	var/launching = FALSE

/mob/living/simple_mob/creature/wendigo/UnarmedAttack(atom/A, proximity)
	if(stat || !proximity || launching || !isliving(A) || A == src)
		return ..()
	switch(a_intent)
		if(I_DISARM)
			knock_down_target(A)
			return TRUE
		if(I_HURT)
			grab_and_launch(A)
			return TRUE
	return ..()

/// Disarm: stuns and floors one mob
/mob/living/simple_mob/creature/wendigo/proc/knock_down_target(mob/living/L)
	setClickCooldown(get_attack_speed())
	face_atom(L)
	do_attack_animation(L)
	playsound(src, 'sound/weapons/punch1.ogg', 75, TRUE)
	visible_message(span_danger("\The [src] slams \the [L] to the ground!"))
	add_attack_logs(src, L, "Wendigo knockdown")
	L.Stun(WENDIGO_DISARM_STUN / WENDIGO_STATUS_TICK)
	L.Weaken(WENDIGO_DISARM_STUN / WENDIGO_STATUS_TICK)

/// Harm: holds the mob for a moment, then throws it the way we are facing
/mob/living/simple_mob/creature/wendigo/proc/grab_and_launch(mob/living/L)
	set waitfor = FALSE
	launching = TRUE
	setClickCooldown(get_attack_speed() + WENDIGO_GRAB_HOLD)
	face_atom(L)
	do_attack_animation(L)
	visible_message(span_danger("\The [src] seizes \the [L]!"))
	add_attack_logs(src, L, "Wendigo grab and launch (harm intent)")
	L.Stun((WENDIGO_GRAB_HOLD + 1 SECOND) / WENDIGO_STATUS_TICK) // held in place until the launch
	sleep(WENDIGO_GRAB_HOLD)
	launching = FALSE
	if(QDELETED(src) || QDELETED(L) || stat || !L.Adjacent(src))
		return
	var/launch_dir = dir
	var/turf/start = get_turf(L)
	visible_message(span_danger("\The [src] hurls \the [L]!"))
	playsound(src, 'sound/weapons/punch1.ogg', 75, TRUE)
	L.throw_at(get_ranged_target_turf(L, launch_dir, WENDIGO_LAUNCH_RANGE), WENDIGO_LAUNCH_RANGE, WENDIGO_LAUNCH_SPEED, src, callback = CALLBACK(src, PROC_REF(launch_landed), L, launch_dir, start))

/// Runs when a launched mob stops moving. If it stopped against something solid and anchored, it is hurt.
/mob/living/simple_mob/creature/wendigo/proc/launch_landed(mob/living/L, launch_dir, turf/start)
	if(QDELETED(L) || get_dist(start, L) >= WENDIGO_LAUNCH_RANGE) // flew the whole way
		return
	var/turf/next = get_step(L, launch_dir)
	if(!next)
		return
	var/blocked = next.density
	if(!blocked)
		for(var/atom/movable/AM in next)
			if(AM.density && AM.anchored)
				blocked = TRUE
				break
	if(!blocked)
		return
	L.visible_message(span_danger("\The [L] slams into \the [next]!"))
	playsound(L, 'sound/weapons/smash.ogg', 75, TRUE)
	L.apply_damage(WENDIGO_LAUNCH_DAMAGE, BRUTE)
	L.Stun(WENDIGO_LAUNCH_STUN / WENDIGO_STATUS_TICK)
