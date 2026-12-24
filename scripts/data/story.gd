extends RefCounted
## What really happened, in the order you find it out. Radiation + a chemical + something alive = the fog.

## The nine papers on the intel board: [what it is, what it says]
const PAPERS := [
	["A raider's map", "Scribbled across the north-west: \"DON'T GO NEAR THE HILL. Nobody who went came back the same.\""],
	["Torn newspaper", "EXPLOSION AT STATION 9. Officials say the accident at the power station was small. Stay indoors and shut your windows until the fog clears."],
	["A soldier's notebook", "\"This isn't just fallout. Fallout settles. This comes back every morning, like something is breathing it out. The things in it won't cross a fire.\""],
	["Delivery note", "To: STATION 9, LOWER LEVEL. 40 drums of COMPOUND K (growth agent). Keep away from heat. Keep away from radiation."],
	["A doctor's letter", "\"He was in the fog for two days with no mask. His bones are longer than they were last week. His teeth are new. He still answers to his name.\""],
	["Map with a red circle", "\"All the tracks lead back to one hill. I found a steel door in the rock, grown over with something like skin. It wasn't always a cave.\""],
	["Station 9 lab report", "\"The sample from under the ice isn't dead. Radiation wakes it up. Compound K makes it grow. It must NEVER be given both.\""],
	["A photograph", "The Station 9 staff picnic. 31 people, smiling. Somebody has crossed out their names and written: Stalker. Stalker. Crawler. Brute."],
	["A hunter's last note", "\"I got as far as the big chamber. The huge one can't move from its nest. When it screams, its chest opens, and something in there glows. Aim for that.\""],
]

## On the bunker wall when you arrive (played at the start, and always on the intel board).
## It answers three things: why there are guns but no food, why the fog doesn't change YOU, and why a medikit works.
const NOTICE := [
	"BUNKER 9-B. Shelter for the staff of Station 9.",
	"Weapons and ammunition for a long siege. The food store was emptied before you got here.",
	"Every medikit holds a dose of blocker. Blocker stops the change.",
	"It does not stop the fog killing you. Wear your mask.",
]

## The last recording, in the lab behind the Mother.
const LAST_LOG := [
	"STATION 9. LAST RECORDING. DR. VERA HOLM.",
	"Three things went wrong on the same night.",
	"The reactor cracked. The drums of Compound K burst.",
	"And the sample from under the ice was in the room between them. It was alive.",
	"It drank the radiation. It ate the chemical. It grew.",
	"The fog is its breath. Everyone who breathed it changed.",
	"First us. Then the whole town. The monsters are the people who lived here.",
	"I was standing nearest when the tank broke. I was the first. They call me Mother now.",
	"If you're hearing this, you've already met me. Thank you.",
	"The bunker by the road was built for us. We never reached it.",
	"It's still growing, in the tank in front of you. Blow it up. Please.",
]

## Over the pictures when the valley has been rebuilt.
const REBUILT := [
	"A wall, a well, a garden. Lights in the windows again.",
	"They came over the hills when they heard the mast: a few at first, then families.",
	"The shop opened. Then the school. Then the lamps came on along the road.",
	"Green came back by itself, the way it does.",
	"Nobody calls it the fog valley any more. They call it home.",
	"You did more than live through it. You put it back.",
]

## Over the pictures at the end.
const ENDING := [
	"The source is dead.",
	"All over the valley, the things in the fog stopped, and lay down.",
	"They had been people once. Now they could rest.",
	"And for the first time since Station 9, the fog began to lift.",
]
