# Fog Apocalypse: the design

A co-op survival game for one to four players. The world is covered in **nuclear fallout fog**. You live in a
bunker with **two windows and one door**. Monsters live in the fog.

Lines marked **(asked)** are the owner's own ideas from 2026-12-19. Lines marked *(filled in)* are choices made
while building, to change freely.

## The bunker
- Two windows, one door, and a **second floor where the food and water are stored**. **(asked)**
- Leave the door open for **more than 10 seconds and the fog gets in**. **(asked)** *(filled in: shut it again and
  the air cleaner clears the fog in about 20 seconds)*
- **Unlimited guns, ammo and armour** inside. **(asked)** *(filled in: you carry a normal amount outside, and refill
  for free at the bunker)*
- **Night vision and thermal vision**, which can be **upgraded**. **(asked)** *(filled in: level 1 works inside the
  bunker, level 2 sees further, level 3 is goggles you can wear outside)*
- *(filled in)* The door can be bashed down at night. Hold E to repair it. Left alone, it lasts most of night 1 but
  only about half a minute on night 7. The windows are sealed gun slots (no fog gets in) with steel shutters.

## The fog
- You can't be in it: it hurts you. With a **gas mask** on you can breathe. **(asked)**
- *(filled in)* One mask hangs by the door for every game; more are in the buildings, always two in the Old House.

## Monsters
- By day they leave you alone **unless you shoot at them or run at them**; then they kill you. **(asked)**
- **At night they're hostile** and hunt you. **(asked)**
- *(filled in)* Their eyes tell you: white = calm, orange = getting angry, red = run.
- *(filled in)* Three kinds: the Stalker (tall and thin), the Crawler (low and fast), the Brute (from night 3, breaks doors).
  (0.7.0 adds three more: see "Three more monsters".)

## People
- **Raiders** with guns come to **steal your loot**. You have to shoot them. **(asked)** *(filled in: they go for the
  food and water upstairs; shoot one carrying loot and he drops it)*

## Staying alive
- You need **food and water**, found in **abandoned buildings** along with other **supplies**. **(asked)**
- If someone dies you can **revive them with a medikit**. **(asked)** *(filled in: on your own you can use your own
  medikit once you're down; in co-op, anyone still down at sunrise gets back up in the bunker)*

## Traps (made at the workbench from scrap, work inside and outside)
- **Noise Maker**: makes a racket and **attracts the monsters to it**. **(asked)**
- **Scare Gun**: **shoots at them and scares them off**. **(asked)**
- *(filled in)* **Shock Plate**: zaps whatever steps on it.

## Playing together
- **Multiplayer**, a couple of players. **(asked)** *(filled in: up to 4 over the same Wi-Fi, or on your own)*

## What really happened (asked, 2026-12-19: "nuclear fallout and chemicals, maybe something biological")
Three things went wrong at **Station 9** on the same night: the reactor cracked, the drums of **Compound K** (a growth
chemical) burst, and between them was a **living sample from under the ice**. Radiation woke it, the chemical fed it.
The fog is its breath. **The monsters are the people who breathed it**: first the lab, then the town. Dr. Vera Holm stood
nearest; she's the Mother. The words are in `scripts/data/story.gd`.

## The ending (asked)
1. **Intel comes from the attacks**: on dead raiders, sometimes on monsters killed at night, +1 for each night survived.
   Pinned on the board it shows one paper at a time and unlocks: 3 = Fire Bombs, 6 = the cave and Blast Charges, 9 = the
   Mother's heart (hits count triple). Easy needs two thirds of that, Hard a third more.
2. **Prepare, then attack the cave** in the north-west. It's grown shut: a Blast Charge opens it. Nests of eggs, guards.
3. **The Mother** can't move. Red rings show where she'll hit. When she screams her chest opens: shoot the heart.
4. **The reveal**: behind her is the lab, and the last recording.
5. **Destroy the source** with a Blast Charge (there are some in the lab), and the fog lifts.

## Blood (asked: "blood and even intestines coming out if people get ripped apart")
Claws tear people open or apart, with guts; a medikit still puts them back together. Settings has an off switch.

## The Metro 2033 ideas (asked, with the owner's choices)
- Ordinary ammo stays free in the bunker; **army rounds** are rare, hit twice as hard and are money.
- **Filters run out only on Hard.** *(5 minutes each; the hooks always have a spare)*
- **A trader who visits** and knocks. *(From day 4, one in four is a raider in disguise: no lantern. Shoot first.)*
- Gun modifications, lights (flares, lamps, a torch you wind up), more weapons, mask details (cracks, dust, blood, a watch),
  **communications** (radio calls, marked spots, the bunker radio), **motion sensors, infrared optics, land mines**.

## Vehicles and a bigger world (asked, 2026-12-19: "improvised vehicles that get you around... like the Goat War game...
mount, dismount, and also upgrade... golf cart type things, ATVs, cars, Humvees, maybe a larger armored vehicle... running
over monsters"; no tanks)
- Five, all in `scripts/data/vehicles.gd`: golf cart, quad bike, old car, Humvee, and **the Ark** *(the name is filled in)*.
  Found broken down, fixed with scrap, kept and saved where you park them.
- *(filled in)* Fuel: the Gas Station gives four cans a day, more turn up in garages and car boots. The golf cart charges
  itself at home and is silent; engines bring calm monsters over for a look.
- Open ones leave you in reach of claws; in closed ones they hit the metal. The Ark (and a sealed cabin) has clean air.
- *(filled in)* The world is about five times bigger: 24 places, a loop of roads, a map (M) that fills in as you explore.
  The day is a bit longer (7 minutes) to make room for it.

## The whole-game review (asked, 2026-12-19: "go over the story, the gameplay, and the code... the Goat War had a lot of
Wi-Fi issues... flag anything"; then "try to do everything, design and the flaws")
What was wrong, and what was done *(all filled in; the owner can change any of it)*:
- **The door couldn't fall** while one person held E (12 health a second). Now 2.6: one person keeps up with four or five
  monsters, so somebody has to shoot. A car parked across the door kept everything out: nothing on wheels fits in the
  doorway now (yellow lines), monsters climb over vehicles, and people can't walk through them.
- **A wrecked vehicle kept you safe for ever.** Wrecks protect nobody and have no clean air. The Mother hurts vehicles
  five times as much.
- **One gas mask for four players.** One on the hooks for each player.
- **The fake trader had a lantern like the real ones.** It never has one now; shooting it is right (and it carries
  intel); pressing E at one springs the trap.
- **Far places weren't worth the trip.** Twice the loot there, and a piece of intel in each. Less comes back each morning.
- **Down with no medikit meant watching until sunrise.** After 45 seconds you can crawl back, without your pack.
- **Noise didn't matter by day.** The third loud shot close to a calm monster makes it attack.
- **Raiders emptied the shelves while you were away exploring.** With nobody home they take much longer over the door.
- The story's gaps: a notice on the bunker wall (why there are guns and no food, why the fog doesn't change you, why a
  medikit works: the blocker); other survivors hide the stashes that refill; the raiders are Cutter's gang, the radio
  voice is Maggie at the Radio Mast; the diary no longer gives the Mother away before the lab does.

## Monsters you can hear, and bodies (asked, 2026-12-19: "really authentic and scary monster sounds... crazy screams,
scratches"; "their body shouldn't just disintegrate like it's a plasma rifle... show the actual being torn apart, and
then maybe some sort of plasma laser gun")
- New voices, all made in code: a scream from two throats that cracks, a wail that's nearly a person crying, clicking
  in the throat, claws down the steel door, the Brute's roar, a death cry. They all scream together when night falls.
- Shot dead, a monster drops and the body stays (12 at most). A big gun, a blast or a bumper tears it apart: head and
  limbs come off, guts come out. With blood and guts switched off they melt away as before.
- **The Plasma Rifle** *(filled in: built at the workbench with the lab's drawings, intel step 2, 30 scrap)*: what it
  hits melts away to nothing.

## Getting two computers together (asked, 2026-12-19: "it's just like the goat game, like the Wi-Fi sharing... we gotta
get this right")
- Found on the owner's Mac: macOS was keeping the game off the Wi-Fi and had never asked (every Godot game looked like
  the same program to it). The Mac app now has its own identity, the game says when the computer is blocking it and
  opens the right setting, and "no answer" says which computer to look at.
- *(filled in)* A **Join again** button after a drop; a **connection log** to look at afterwards; "NO WORD FROM THE
  HOST" on screen when the Wi-Fi goes quiet; friends are told at once when the host leaves; the join code stays the
  same for an evening.

## A map and scanner on the screen (asked, 2026-12-22: "we should have an on screen map and sensor to buildings, monsters, etc")
- A little map, top right, always there: you in the middle, the way you look is up. Buildings (a "?" until somebody
  has been inside), roads, the bunker (on the edge when it's too far to fit), vehicles, friends, marked spots.
- Its scanner shows every living thing within 45 m (`GD.SCAN_RANGE`), through walls and fog: red hunts you, amber
  doesn't (yet), blue is the trader; and a line under it says how many. A quiet blip when hunters turn up.
- *(filled in)* Motion sensors from the workbench now also put what moves near them on this map and on the big map
  (M), however far away you are: a ring of them is an early warning. Esc > "Show the map and scanner" puts it away
  for anyone who wants the fog to stay frightening.

## The yellow marker (asked, 2026-12-22: "directions... if there's an objective, they just have to get it on the map")
- The thing to do now (the box, top left) has a place whenever it is one: the nearest thing to search, the bunker's
  door, the board for intel, the workbench, the cave mouth, the tank. That place is a yellow diamond on the little
  map (with a dotted line from you, on the edge when it's far), on the big map ("GO HERE"), on the compass, and
  floating in the world with the metres under it. Behind you or off to the side: an arrow at that edge of the screen.
- *(filled in)* From outside, anything in the bunker is shown as its door; once inside, the marker moves to the thing
  itself (upstairs shelves included). Nothing is sent over the Wi-Fi: each computer works out its own.

## Experience, levels and a bounty (asked, 2026-12-22: "some reward for killing monsters. Money, or xp to level up")
- Both. Every kill gives experience (crawler 15, stalker 25, raider 40, brute 90, the Mother 400 for everybody).
  The one who kills it gets all of it and everybody else alive gets half, so nobody is left behind. A trap, fire or
  a blast is half for everybody.
- Levels 1 to 10 (100, 300, 600 ... 4500 XP). Each level: guns and knife hit 5% harder, 6 more health, and a new
  level patches you up. Your level stays with you (saves, dropping out and joining again) and shows next to your name.
- Money: army rounds were already the money. The one who kills a monster gets a bounty: 1 round, 4 for a brute.
- *(filled in)* Raiders already drop a bag, so no bounty for them. Hard mode is not made easier on purpose: at level
  10 you hit 45% harder, about what a second player adds.

## After the fog (asked, 2026-12-24: "One of the kids ended up beating it and getting the fog to go away. Maybe there could be an ending as well, and a chance to like explore and rebuild a little bit")
- The ending used to stop at the credits. Now the host's end screen has **Keep going: rebuild the valley**: it's the
  next morning, same bunker, same guns, levels and vehicles. Blue sky, birds, no masks, the door can stay open, and
  you can see every place from far off. Days and nights go on (the nights are properly dark).
- **The danger fades instead of vanishing** (the owner chose this over a fully peaceful valley): the first night has
  about 60% of the usual monsters, then fewer each night, and from the fifth night none. Raiders still come now and
  then (never more than three), and traders too.
- **Rebuilding**, with scrap, by holding E at a yellow sign (scrap from your pack, or from the bench). Friends can
  each put scrap into the same thing. The yellow marker always points at the next one:
  - Garden (8): 2 food on the shelf every morning. Well (8): 2 water.
  - Radio Mast (12, far to the north-west: take a vehicle): survivors hear it. A real trader every day.
  - Old House, Farmhouse, Red House, Cabin (8 each, after the mast): a family moves into each, with a lamp at the
    door and light in the windows at night, and brings 2 scrap every morning.
  - Wall and Gate (24): right round the bunker's yard. The only way in is the gate.
- **The whole map** (asked the same day: "the ending showing the whole map rebuilt and then people coming back and
  nicer things... walk around and fix things and get the whole area back to like a modern state"):
  - Every other place can be **opened again** once the mast works (6 scrap near the bunker, 8 far off): a green OPEN
    board, a flag, a lamp, people outside. Most give something every morning (shop, market and barn: food; clinic and
    hospital: a medikit; garage, depot and junkyard: scrap). The gas station's pumps never run dry, the police
    station ends the raids, the checkpoint keeps false traders out.
  - **Power** (12): a transformer by the road, and a lamp on every pole in the valley, lit at night.
  - **Green comes back by itself** over three days: the grass, and leaves on the trees, one tree after another.
  - As more is rebuilt the roads get patched and painted, the walls lose their grime, the old dead are buried, and
    people walk the main road by day.
  - The big map (M) shows what can be rebuilt (yellow) and what's done (green).
- **Dying to a monster** (0.9.0, asked 24 December: "if you die from the monsters, it should be like Dead Space
  style, like death scene where it shows the monster ... completely destroying you ... and then show which one killed
  you or the group of them"): the one that lands the last blow stays on you for about six seconds and the ones
  right there join in (so friends get a clear shot, and killing it drops you). One scene for each body: the tall
  ones lift you and pull you in two, the crawlers pin you and stab, the brute slams you on the ground. The one who
  died sees the start through their own eyes, then from outside; then "KILLED BY A STALKER and 2 Crawlers" with
  the monsters in a row and one line of advice. It changes no rule: you're down at the blow and a medikit works at
  any moment. Gore off: nothing torn, no body in its hands.
- **Getting there again** (0.8.1, agreed 24 December: a game beaten in 0.7.0 had been thrown away): the main menu has
  "After the fog: rebuild the valley", which starts a new game the morning after day 5 with level 4 and a full
  shelf (`GD.HEAD_START`); and a won game is kept, so Continue goes on after the fog.
- **A second, quieter ending** when all 25 are done: pictures of the valley, "THE VALLEY LIVES AGAIN", and then
  you can stay.
- *(filled in)* every project pays 60 experience to everybody; the settlers are for show (nothing hunts them);
  the ground beyond the valley still kills.

## Three more monsters, and quicker repairs (asked, 2026-12-22: "try more diverse monsters and see how scary you can make things. we have night vision, thermal and a flash light. repairing vehicles seems to take a while")
- The old three stay as they are (the owner is happy with them). Each new one is built round one of the tools:
  - **The Pale One** (torch): only at night. Bone white, no eyes, no voice. It only moves in the dark: a torch, a
    lamp, a flare, a fire or headlights on it and it stops exactly as it was. Look away and it comes, fast. It is
    cold, so thermal and the scanner can't see it (night vision and motion sensors can). One lives in the cave.
  - **The Howler** (thermal, to pick it out far off): keeps out of reach and calls. By day every calm monster within
    60 m comes running; at night a couple more come out of the fog. Kill it first: the yellow marker points at it.
  - **The Spitter** (keep moving): stands off and spits acid at where you are going to be. A green ring shows where
    it lands; out of the ring it misses. It burns, cracks and smears your mask (Z).
- From day 2, a few more each day, never more than about a third of what turns up. The first time anybody meets one,
  the screen says what it is and what to do.
- A real trader can't be hurt (asked the same day: "I shoot anything that moves in the fog"); the fake one still can.
- Repairs: each piece of scrap mends about twice as much and goes on twice as fast, and the prompt says how many
  pieces get the engine started (the Ark: 4, was 10).

## Joining made easy (asked, 2026-12-21: "does anything from the goat war code session help?", then "Yes, drop the code")
- No join code: friends click the bunker in the list and they're in. (The owner decided the same for Goat War Front:
  kids at home don't need one.) A host can still tick "Ask friends for a code".
- From Goat War Front's two-Mac sessions: joining keeps trying for 24 seconds; games are also found by asking every
  address on the home network; and a game that this computer can hear but can't reach says so in the list, with
  what to switch on, before anybody presses it.

## The buttons on the screen (asked, 2026-12-19: "should have option when pressing escape to have the button control on screen")
- Esc > "What the buttons do": every button, on foot and in a vehicle (`hud.keys()`, one list for this page and the
  short list at the side of the screen). A tick there and in Settings keeps the short list on the screen (H does the
  same); with it off, a small "H the buttons" stays at the side so nobody loses it for good.

## Ideas for later
- Still the owner's call: should fixing the door cost scrap? Should the ending come sooner or later (9 intel)?
- Raiders in their own cars; something big enough to chase the Ark.
- A trader's outpost to walk to. More kinds of raid. Weather: black rain, ash storms.
- A vehicle, more kinds of monster, phones.
