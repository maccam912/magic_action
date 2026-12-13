extends RefCounted

const SCHOOLS = ["fire","water","lightning","wind","ice","earth","nature","void"]
const HUES = {
	"fire":"ff773b","water":"46c7fc","lightning":"c4a1ff","wind":"74ffe1",
	"ice":"a6eeff","earth":"ffc56b","nature":"9ce96e","void":"f593d9",
	"star":"ffeda3","blink":"72ffe7","warning":"ff4858","oil":"c87c40",
	"steam":"bde5e3","heal":"87ffad","burn":"ff622b","frost":"82deff",
	"embers":"ff5830","surge":"b170ff","web":"ead5d4","thorn":"b26d50"
}
# Name, seconds to recharge, level learned, description. Columns are the four
# spells per school. Slots hold indices so save files keep custom loadouts.
const SPRING_START = 24
const SPELLS = [
	["Cinder",2.8,1,"Burst into flame. Ignites oil and briars. Steam blinds the soaked."],
	["Raincall",4.2,1,"Drench a wide area. Douses flame. Wet foes conduct lightning."],
	["Fork",3.6,1,"Lightning leaps between foes. Wet targets take double and stagger."],
	["Gale",3.0,1,"Blast nearby foes over ledges or into walls. Shatters ice."],
	["Rime",4.6,1,"Chill an area. Freeze wet foes solid or make a bridge over a rift."],
	["Fault",4.0,1,"Raise a line of stone. Shatter frozen foes. Bridge a nearby rift."],
	["Briar",5.2,1,"Entangle enemies in thorns. Roots last longer in water."],
	["Undertow",5.0,1,"Drag a crowd to a single point, interrupting their attacks."],
	["Sunfall",5.2,2,"Call down a delayed meteor. The impact breaks frozen shells."],
	["Breaker",3.4,2,"Send a wide wave through foes. Soaks and drives them back."],
	["Stormglass",6.0,3,"A storm strikes the same ground four times. Conducts through water."],
	["Zephyr",6.2,3,"A tailwind clears shots, hastens you and quickens staff fire."],
	["Whiteout",6.5,4,"A blizzard lingers, repeatedly freezing everything within."],
	["Citadel",8.0,4,"Wrap yourself in stone for a heavy shield. Quake on cast."],
	["Bloom",8.0,5,"Gain health and leave a healing garden that binds trespassers."],
	["Tithe",4.5,5,"Siphon life from all nearby enemies. Each restores health."],
	["Corona",6.5,6,"A moving crown of fire scorches nearby enemies for four seconds."],
	["Wellspring",6.4,6,"Wash the battlefield, renew health and cleanse all hostile shots."],
	["Thunderhead",6.5,7,"A roaming storm follows you, hunting a new target each beat."],
	["Cyclone",5.5,7,"A vortex pulls enemies in, then flings them outward."],
	["Hoarfrost",5.0,8,"Gain a shield and freeze every foe in arm’s reach, even dry ones."],
	["Cataclysm",6.4,8,"Three expanding seismic shocks shatter ice and stagger foes."],
	["Nightshade",5.4,9,"Sow volatile spores. They bloom in three poisonous bursts."],
	["Eclipse",7.5,9,"Rend the sky. Executes wounded foes and weakens the strong."],
	# The last column unlocks in order of discovery, regardless of route.
	["Wildfire",5.6,0,"Ignite your target. Up to five nearby foes already burning erupt in a chain of explosions."],
	["Riptide",5.0,0,"Draw a crowd into a deep pool. Pull them off high ground or set up a lightning strike."],
	["Ley Storm",6.8,0,"Strike your target and every nearby pool. Drain hostile currents and shock anyone standing in water."],
	["Reversal",5.4,0,"Send hostile missiles back into the fray. Each shot adds damage to a gust at your target."],
	["Ice Road",5.3,0,"Lay down a road of frost. Chill foes, then freeze them as the ice splinters back toward you."],
	["Bulwark",6.4,0,"Hurl foes into walls or over cliffs. Gain a shield for each nearby enemy caught in the quake."],
	["Reclaim",7.0,0,"Turn hostile ground into healing gardens. Each patch cleansed restores health and entangles foes."],
	["Borrowed Time",9.5,0,"Weaken nearby enemies and interrupt their attacks. Refill your other bound spells and Blink."],
]
const LOOT = [
	["Censer of Crows",0,"fire","Fire leaves a second explosion."],
	["Saltglass",0,"water","Water magic restores 8% health."],
	["Sky Needle",0,"lightning","Lightning repeats at half strength."],
	["Kite String",0,"wind","Wind casts recharge Blink."],
	["Winter Veil",1,"ice","Frozen foes stay frozen longer."],
	["Gilded Shell",1,"earth","Take 20% less damage."],
	["Wild Silk",1,"nature","Kills restore 5% health."],
	["Duskweave",1,"void","Blink leaves a crushing void."],
	["Bell Shard",2,"star","Staff bolts splash nearby enemies."],
	["Tide Dial",2,"water","Spells recharge 17% faster."],
	["Briar Crown",2,"nature","Return a burst of thorns when struck."],
	["Twin Moons",2,"void","Blink twice as often."],
]
const SLOTS = ["Focus","Mantle","Charm"]
static func color(key: String) -> Color:
	return Color(HUES.get(key,"fff2c5"))

static func school(index: int) -> String:
	return SCHOOLS[index % 8]

static func scale_for(rank: int) -> int:
	return 6 + rank*3
