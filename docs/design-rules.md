# Design rules

What Mark has asked for. These win over anyone's own taste. If a new request goes against one, follow the request and update the rule.

[Our own choices](#our-own-choices) at the end were made while building and never ruled on, so they are easier to change.

## The game

- It is played in a browser and is made for phones first. Computers get WASD and the mouse. The game works out which one it is on.
- Landscape only.
- Use free sounds that allow commercial use and editing. Keep the source and terms with the game.
- Keep footsteps quiet. Leave gaps between gusts of wind and let the surroundings change how much wind is heard.
- It will be multiplayer: small groups first, one big world later. It is moved to the backend one whole system at a time; [multiplayer.md](multiplayer.md) says how far it is.
- On a bad connection the phone keeps the game running on its own, and goes back to what the server says if the two differ too much. A zombie on screen must not just stand still, and nothing the player cannot see may hurt them because of the connection.
- Players in a group cannot hurt each other. Shots pass through friends.
- Joining a friend by their link should be quick. A long wait with a still picture reads as being stuck, so loading always shows that it goes on.
- When one of a group dies, they watch the others until everyone is dead. Then the run is over.
- Not like Vampire Survivors: zombies do not stream towards you. They stand idle until they notice you.
- No waves, no zombies-left count and no kill count.
- Walking takes a brief moment to get up to speed and to stop, short enough not to feel clunky. The player can sprint while energy lasts.
- The world is continuous. You can start at any address and keep walking, and it must stay smooth.

## Look

- **Pixel art, in higher definition than Minecraft.** Pixels are visible and crisp, but much finer than Minecraft's.
- **All text is in Jersey 25**, a pixel font, in the game and on the admin site. Anything new uses it too.
- **Text has its own sizes on phones and on computers.** They are larger on phones.
- **Pixels are the same size on everything in the world**: ground, trees, buildings, cars, furniture, and the player. The size is the player's, 33 pixels to a world unit. First-person models have finer pixels. Zombie textures and melee weapons match the density of the painted weapon icons. Hands, forearms and guns have twice that density in each direction.
- **Rooms have wooden floorboards, tiles or carpet**, whichever suits the room.
- **Models are angular.** Use flat faces at whatever angles are needed. No curves, and no bodies built from boxes like a Minecraft player.
- **Ground textures tile without showing it.** Tiles blend into each other and are turned all four ways to hide the repeat.
- **Sidewalks are slabs that follow the sidewalk** and turn with it, not a grid laid over the map. Joints run straight across, a corner is a slab of its own, and no sidewalk lies on top of another. They are 1.8 real meters wide: Mark had 10% taken off.
- **Crosswalks look like real ones:** straight, evenly spaced lines square to the road, nearly from kerb to kerb, with light wear. Nothing on the ground may flicker or poke through something else.
- **Streets have painted lines:** down the middle of two-way ones, and between lanes where a street is wide enough for more. They are made up from the width of the street, and only whether it is one-way comes from the map.
- **Streets have curbs.** Asphalt must not just blend into the grass.
- Tree leaves and trunks are textured too.
- **Weapons in the hand are detailed, and so are the hands.** Each gun is a model of its own that comes as close to the real gun as the style allows, in the colors of its painted picture. Hands have a palm and fingers. The wrists should follow the line of the forearms when aiming. Use a few broad planes for the thumb, with a visible bend and a flat nail. Give guns weight through the way the hands move, with a short kick and a slower return to the sights.
- **Every animation of the player is checked in first person before it is merged**, to make sure it looks good there.
- When the player changes direction, the body turns there with moving legs. It never snaps round.
- **Weapons are shown as big as they really are**, next to each other: in the hotbar, the inventory, the gun panel and the admin menu, and pistols in the player's hands too. A small pistol must look small, not be scaled up to the size of the others. In the hands, all weapons are exaggerated by the same 25%, for looks only.
- **Guns are stylized pixel art made from real photos**, with our own tool that mixes AI and code ([`tools/gun-art/`](../tools/gun-art/README.md)). There will be many, so they must look like one set. Mark picked the look: repainted by AI, at a resolution halfway between the 96 and 56 pixel wide tests (`painted-medium`). The hammer gets the same look, with its handle on the left, its head on the right and the striking face down.
- The player has walking, running and dying animations, and holds its arms to suit what is in hand: a gun in both hands, a one-handed melee weapon, or nothing.
- **Keep both hands moving naturally through a reload.** The gun hand follows a shallow arc as the other hand changes magazines. Avoid repeated bobbing towards the camera or holding the gun rigid. Let the hands speed up and slow down at different times, with a distinct push as the magazine seats and a snap as the slide or bolt closes.
- A gun must not bob quickly or in an obvious loop while running.
- **Trees have branches and real foliage**, never one shape for a whole crown. They stay simple models that are quick to draw, and look decent from eye level.
- Trees vary in kind, height and size, and each grows its own way from its seed.
- **Small tufts of grass, bushes and a few flowers grow on open ground.** Flowers stay sparing.
- The grass has many different ground tiles, so that lawns do not all look alike.
- **The sun moves with the time of day, and every shadow turns with it.** Around sunrise and sunset the whole picture gets a soft orange filter. Night follows day. The time can be changed in the game.
- **The game is played in first person, and only that.** It began as a joke of a mode in a game seen from above, and Mark liked it so much that he moved the whole game to it. Design and judge everything from eye level. Rules here that speak of the view from above are older.
- **Walls never move or drop to show what is behind them.**
- **The player's shoulders never show**, whether swinging, reloading or just holding something, and a melee weapon stays on the screen for the whole swing.
- **The arms and the gun stay with the view.** They may trail it a little, but not move away from it when the player looks around quickly. The left hand stays on the gun until it reaches for the magazine. Running adds very little movement to a reload.
- **Every animation of the player is checked in first person** before it goes in, to make sure that it looks good from there. Look at all of it: standing and running, looking up, level and down, on a wide screen and a phone's.

## Map

- Streets, buildings, parks and water come from real map data.
- **The land has its real hills** (Mark, 2026-12-25): "it should use real topographical data of the US and then have the world fit it", with buildings, roads and "basically everything" on it.
- **Rivers are real rivers, with bridges over them** (Mark, 2026-12-25): rivers were "just like blue lines lol", and there should be a pass to add them to the game, which "may also include adding bridges of various types".
- **Roads on hills are smooth, like real roads** (Mark, 2026-12-25): the first hills made roads "really bumpy unlike real roads", where "half the road might be [bumpy] and the other half flat". A street must not wave up and down beside buildings, nor tilt to one side.
- **Never invent fences, except around backyards.** Anywhere else, draw one only where the map data has it. The same goes for traffic lights, stop signs, crosswalks and other street objects, except benches and trash cans in cities, and power poles.
- **City streets get a bench now and then, and some intersections a trash can.** Only occasionally: most intersections must have none.
- **Streets have power poles, with cables connecting them** (Mark, 2026-12-24). On the block around the church in Erwin they stand where the real ones do, as near as we could tell by looking.
- Broken-down cars stand about at random: sedans, pickup trucks, SUVs, minivans and sports cars, and crashed sedans, pickups and SUVs. How common each kind and color is follows real roads.
- Every kind of car also has a clean model that is not broken, to use for vehicles later.
- **What is made up stays put.** Trees, plants, sidewalks, cars and the like are the same at a place wherever the run started and from whichever way the player comes.
- **The first place to get right is the First Christian Church in Erwin, Tennessee**, and runs start there. It should match the real one, with its door in the right place and walkways up to the building, and its white columns, front steps, steeple and stained-glass windows.
- **The whole block around that church should match the real one** (Mark, 2026-12-24): both sides of its street, building by building.
- A building there must match from every street side, windows too (Mark, 2026-12-24, on stained glass where the real one has plain windows). Look at each side in Street View before setting it.
- **Erwin grows along South Main Avenue** (Mark, 2026-12-25): the two blocks after the hotel, up to Gay Street, are matched too.
- **The Iona Street section is matched next** (Mark, 2026-12-25): the utilities warehouse, its yard and office, the white house and the churchyard. Mark welcomes more decorations outside of buildings, made to be used again, and five more kinds of furniture there that can be looted.
- **Buildings have deteriorated** (Mark, 2026-12-25), all over the map. Damage may be drawn flat on the walls or be parts that are missing, as we see fit. Mark also welcomed five more building details and five more kinds of furniture. Our choices: four steps from looked after to in ruins, most buildings only a little worn, holes to see and shoot through but not to walk through, and which pieces were added.
- **Other buildings on the map use the new pieces as well** (Mark, 2026-12-25): furniture and building decorations made for Erwin, old and new, turn up wherever they suit the kind of building.
- **What we build for one real building must be reusable for others** (Mark, 2026-12-24, about the parts of that church). So a part is a detail that can be picked for any building, and is never made for one alone.
- **Extra detail must not make the map slow to load.** It is streamed in with the map, and only what differs from the map data is stored.
- A door someone put by hand comes before all of this. Otherwise doors go where the map data suggests: a marked entrance, then the end of a driveway or path, then the side facing the street.
- Sidewalks must not sit right up against the houses.
- **Sidewalks are made up where the map lacks them.** They must connect crosswalks, must not overlap a building, and run along roads. Mark asked for more rules like these; all of them are listed in [`sidewalk_maker.gd`](../frontend/map/ground/sidewalk_maker.gd).
- **Houses have driveways where it makes sense, always joined to a road.** They come from the seed of the place. The rules are listed in [`driveway_maker.gd`](../frontend/map/ground/driveway_maker.gd).
- **A driveway always leads to a garage.** The garage is a big room of the house with space for one or two cars, or stands apart from it, as many do in Chicago. **One that stands apart is always a building the map has.** No building is ever made up for it. Instead, a small building near a larger home is taken to be its garage, and any other house has the garage inside. Small houses get one for a single car. A house without a driveway needs none. Garage doors are open or closed at random.
- **Houses that stand alone have backyards where it makes sense, not townhouses.** A backyard can have a garden, a fence, a patio or porch, and a pool. The rules are listed in [`backyard_maker.gd`](../frontend/map/yards/backyard_maker.gd).
- **Fences must look right from above too.** The player sees over most of them, so boards, rails and posts are solid, not pictures on a box.
- Trees grow on ordinary streets as well as in parks. Use mapped trees where there are any. How many grow follows map data on real tree cover, both ways: many where it is leafy, none where it is bare. On top of that, there are 10% more trees everywhere (Mark, 2026-12-24).
- Houses get rooms from a set of rules drawn from real houses, written so more can be added. Rooms suit the size and use of the building, and every building with more than one floor gets stairs. Stairs are objects the player walks up to reach another floor. The rules are in [houses.md](houses.md).
- **Apartment buildings look like apartments: units that repeat**, laid out by a set of rules, and with windows. The rules are in [apartments.md](apartments.md).
- Rooms are furnished by what they are: a table and chairs in a dining room, a bed and nightstand in a bedroom, a couch and a TV on its stand in a living room, a sink and toilet in a half bath, and a shower as well in a full one. A home office has a desk with a computer and an office chair. A kitchen has a full set: counters, an island, a stovetop and a sink. Bookshelves decorate home offices, bedrooms and living rooms.
- **Kitchens are a set of pieces that connect**: counters with drawers, cabinets, a stovetop, a refrigerator and a dishwasher (Mark, 2026-12-25). Nightstands and office desks have drawers too. There are metal racks for garages and the like, and stacks of paper boxes. All of it can be looted.
- **Whatever can be looted is highlighted in yellow** (Mark, 2026-12-25): that furniture, and the trunks of cars, which can be looted too. **Only about 1 in 15 things can be looted** (Mark, 2026-12-25), and only those are highlighted. How searching works and what is found is our choice so far: see [looting.md](looting.md).
- Rugs in bedrooms and living rooms are flat sprites on the ground, not models. So are paintings on walls, for performance.
- **A house has a limited number of each kind of room.** It never has three living rooms, for example.
- **There are light switches near doorways where it makes sense**, as a small texture for decoration.
- There are floor lamps, tables with a lamp, and vases in different colors. Claude chose which rooms they stand in.
- Houses can have a foyer, with a sitting bench and a shoe rack.
- **Churches have pews, a stand for the pastor and a cross on the wall.** Pieces made for one real building are made to be used in others too.
- Each kind of furniture lists the room types it can stand in, and rooms are laid out procedurally from the seed. Couches come in many variations. New furniture is chosen for how many kinds of room can use it (Mark, 2026-12-25).
- **Nothing dims the rooms of a building the player is not in.** Only window glass still darkens with distance, as it mirrors the sky. Mark had asked for dim insides for the view from above, and had them removed once the game was first person.
- **Hospitals and medical clinics are the real ones.** They come from outside lists of addresses, kept in the backend and placed on the game's map, not from what the map data calls a building.
- **Buildings with two or more floors show all of them from outside**, until the player goes in. The walls are seamless: no gaps at corners, and no line or step between floors.
- **Every house has a roof that follows its shape.** Not all may be a plain upside-down V: a roof has at least one turn, unless the house really is that simple. They need not be complicated.
- **Roofs are covered in tiles that vary in color and size.**
- **Buildings have windows.** Houses came first; Mark found them the easiest to design for.
- **Real buildings can be corrected by hand.** In a building, the admin menu picks its type and what it is made of outside, with what the map data says picked at first. More details will follow, and they must stream in with the map and never be a lot to load.
- **The player sees far, and a phone can still run it** (Mark, 2026-12-24). Past a certain range the map is "a lower detail interpretation of what it should look like", and the detail comes as the player gets close. Only buildings and the land need to be there, no zombies. Large forests, mountains and a skyline are to live in the sky later.
- **Far away buildings and trees are flat, not 3D** (Mark, 2026-12-24). Each is a card that faces the player. Where "far away" begins is our choice: 200 m.
- **Things do not pop in** (Mark, 2026-12-25). Mark saw power poles turn up as he walked: they belong in what is seen from afar, and "instead of things popping in, this should kind of fade in when loading in". How long a fade takes, and from how far poles are seen, are our choices: 0.8 seconds, and 190 m.
- OpenFreeMap is the base map, with Overture's details layered on top.
- For testing, Illinois and North Carolina are loaded ahead of time.

## Zombies

- They look like decaying humans, not green monsters. There are men and women, each with a model of their own, and women have less health.
- There are fat zombies too, a man and a woman, each with more health than the standard one.
- **There are muscular zombies, a man and a woman. They are the strongest by far, and the fastest on two legs.** Only crawlers may outrun them.
- **Crawlers run on all fours**, faster than muscular zombies. They have little health but do a lot of damage. Some gallop, which is faster still.
- **The faster a type of zombie, the larger its detection radius.** It can be changed for each type on the admin site.
- There are about 10% more zombies everywhere than first built, at Mark's request.
- There are three ways of walking, and each zombie gets one at random.
- **Zombies used to be ordinary people.** Give every build at least five choices each for tops, bottoms, shoes, and everyday hairstyles. Mix the four independently and use muted natural hair colours across all builds. Muscular zombies wear everyday clothes too. Keep the skin sallow and decomposed.
- **Some zombies run at the player**, by chance. Every type has a running animation.
- The animations zombies have are written down in [zombies.md](zombies.md), so that a new type gets them all. Keep it up to date.
- **Dead zombies lie about as decoration**, placed from the run's seed: three ways of lying, and two of sitting against a wall. A few of them get up, by chance, with an animation. Until then nothing gives them away, least of all the minimap.
- The backend holds each type's stats, as it does the guns'.
- They see ahead of them within one radius, and hear gunshots within another, larger one.
- **They do not notice a player behind them**, so the player can sneak up on them. They see farther ahead than they did in the view from above.
- They ragdoll when they die, and stop being physics objects once they lie still, to keep the game fast.
- **A zombie hit with a melee weapon staggers**, with an animation of its own.
- **Zombies attack as the player swings**: they wind up, strike and recover. Being close to one does not hurt by itself. If the player hits a zombie in the middle of its attack, the attack is cancelled.
- Each type has its own attack speed, and its own stagger, which is how hard its hit throws the player off balance. For now, fat zombies attack slower and harder than the others, and men slower and harder than women.
- **Being hit must be felt.** A small blood splatter or a hit indicator shows it, and the player staggers.
- **Blood must be satisfying**, melee most of all. There are three kinds that look different: a zombie being shot, one hit with a melee weapon, and one dying.
- **Blood is realistic, and there is little of it.** How much grows with the weapon's power. Every hit has a splatter at the point of impact. No flying droplets that look like objects: Mark found them weird, and the first version far too much.
- A dead zombie always falls over. It never stays on its feet.
- How hard a body is thrown depends on the weapon (a pistol less than a shotgun) and is adjustable.

## Guns

- Weapons come in seven categories, each filling a niche: pistols, melee, shotguns, rifles, SMGs, snipers and machine guns. Melee is there from the start, shotguns and rifles come in the early game, and SMGs, snipers and machine guns mid-game. The plan, and what is not built yet, is in [weapons.md](weapons.md).
- The backend holds each gun's stats and serves them to the game: name, type, damage, magazine size, power, accuracy, recoil, sway and ammo type. How fast it fires and reloads and how far it is heard are there too, since the admin site.
- The guns so far are three pistols, the Beretta 21A Bobcat (.22 LR, power 1), the M1911 (.45, power 3) and the Glock 19 (9mm, power 2), and one rifle, the Ruger 10/22 (.22 LR, power 1). Magazines are the size of the real ones. Mark will come back to damage.
- **The Bobcat is the first pistol on the tier list**, the cheap and common one. The list is in [weapons.md](weapons.md#pistol-tiers).
- **The Ruger 10/22 is the first rifle.** It fires the same cartridge as the Bobcat and does a little more damage, because its barrel is long.
- Power goes from 1 to 10. It is how hard a shot knocks zombies back, and also how big the muzzle flash is and how thick the bullet trail is. The trail varies only slightly: none may look thick.
- **Each gun has a standing accuracy and a moving accuracy, which is a lot worse.** Setting off quickly brings the first down to the second, and slowing down quickly brings it back.
- **Each gun has vertical and horizontal recoil**: how much it jumps up and sideways when it fires.
- **The crosshair shows how far shots can stray right now.** Computers get a smaller, tighter one than phones.
- **A bullet that strikes a zombie's head is a headshot and does 50% more damage.**
- A shot has two parts: a muzzle flash at the gun, and a trail that flies ahead as a short moving line. The trail is not a ray across the screen, and not a physics object.
- Weapons and ammo can be found, and also bought with a currency. Neither is built, and Mark has yet to design the progression system.

## Melee

- **A swing has weight, as in Dark Souls**: a brief wind-up, the swing, and a finishing movement. Never one hitting animation on repeat.
- The backend holds each melee weapon's stats too, among them power, length, weight and damage type (blunt or sharp).
- **Swings use the energy bar**, the same one as sprinting.
- **Melee makes noise that zombies hear**, always less than a gun, and blunt more than sharp.

## Screen

- **Top middle: four narrow bars, for health, energy, thirst and hunger.** The backend keeps track of all four.
- Bottom middle: the hotbar. Two weapon slots, one above the other; to their right two slots called **Hands**, for things that are **not** weapons; to the right of those a bag, drawn without a background, that opens the inventory.
- The inventory is laid out like Tarkov's, and has no background. Tabs at the top: Inventory and Health. The body is an outline in Tarkov's style, not a filled grey figure. Below it are energy, thirst and hunger, as an icon with the number left of the most, not as bars.
- No text in the inventory explains how to drag or turn things.
- **The player is a man or a woman, and what is worn shows on the body.** With nothing on, he is in underwear and she in a bra and shorts.
- Jeans come in any shade from light blue through blue to black, cargo pants in dark green, gray and black, and T-shirts in any color.
- **Health is kept for each part of the body**, each with a bar of its own: head 25, arms 30, torso 50 and legs 35, 140 in all. The two arms count as one part, and so do the legs.
- **A zombie's hit lands on the head 10% of the time, the arms 35%, the torso 40% and the legs 15%.** When the head or torso has nothing left, the player dies at once.
- **With nothing left in the legs, the player moves 50% slower and cannot sprint. With nothing left in the arms, melee does 75% less damage, swings are 50% slower, and guns are 50% less accurate.**
- There are slots to wear a backpack, a vest, a jacket, a shirt and pants. **All room to carry things comes from what is worn**; there is no bag of its own.
- **Pockets do not connect.** Jeans have two pockets of 2x2, side by side. Cargo pants have four, laid out in a square. Nothing can lie across two of them. **Shirts never have room.**
- **A new run starts in only a T-shirt and jeans**: no backpack and no jacket.
- **Do not add gear Mark has not asked for.** There are a backpack, a vest, a T-shirt, jeans and cargo pants. The jacket slot is empty until he asks for a jacket.
- **Jeans and cargo pants take 3% off the damage the player gets, and a T-shirt 1%.** The backend holds these numbers.
- Each piece has a color of its own: jeans from light blue through blue to black, cargo pants a shade of dark green, gray or black, and T-shirts any color.
- The slots in the inventory are 15% smaller than they first were; those looked too big.
- Supplies in the two hand slots have their own textured angular 3D models and can be used with the normal attack control. Use is timed; it slows walking, stops sprinting and is cancelled by damage, switching hands or opening a menu. The item is only spent on completion. Medical supplies held in hand treat the body part missing the most HP.
- Tapping a thing in the inventory turns it. A supply is selected with a tap, then used on its matching bar; it may also be dragged to that bar. Tapping a selected long supply again turns it in its pocket.
- Pistols take 2x2 cells of that room, and the hammer 1x3.
- **The player starts with a pocket knife as the second weapon.** It comes before the hammer: short reach, little damage, fast.
- The sprint button is on the right side, and so is a reload button.
- Top left: the minimap. **It is a circle and turns so that the way the player looks is up. A small cross marks the middle, lies over the map and never turns.** No arrow there. It shows a zombie only once the player has encountered it, and never through a wall. It marks the doors of buildings, and has only an N on its border, no E, S or W, which goes round as it turns. It is textured pixel art, to match the touch controls.
- **A tap or click on the minimap, or M, opens a full map.** It can be dragged around, and it never shows zombies.
- Right of the minimap: the held gun's icon with its magazine, current / maximum. No card behind it.
- **Escape opens a small menu in the middle of the screen.** On a phone, the gear button just under the minimap opens it.
- The settings open from that menu. There is no Admin button.
- **The settings are a sidebar along the right edge of the screen, not a window in the middle.** It lists only settings that work, without placeholders, and has an Admin tab. Admin opens a second sidebar to the right of the first, with categories such as Items. **They lie on top of the game: the view behind them never moves.**
- Every menu must be easy to close with a thumb.
- The touch controls are pixel art like the rest of the game, see-through but easy to make out, with icons and no text.
- The admin menu can give the player any item in the game.
- **The player can aim down the sights of every gun.** Every shot then goes exactly where the sights point, but the gun sways. How much is a stat of each gun, `sway`, on the admin site.
- **Space jumps and Ctrl crouches.** Space does not shoot. Crouching, walking in a crouch and jumping each have an animation of their own.
- In first person the left thumb moves, the right one looks around, and a button fires. The settings have a slider for how fast looking around goes.
- **There is one set of touch controls** (Mark, 2026-12-25): the left thumb moves with a stick, a finger on the right looks around, and a button fires. Two sticks and Tap to shoot, from when the game was seen from above, are gone.

## Interactions

- **An interaction menu opens on the screen to do something by hand**, such as picking a lock or turning a car key. More kinds can follow.
- Every one is played with touch and with mouse and keyboard.
- **Picking a lock** takes two tools, one for each thumb: a wrench that turns the lock, and a pick that moves in and out. It has levels of difficulty.
- **Starting a car** is moving the key to its slot and then turning it.
- **The lock pick is an item**, drawn with the item painter like the weapons. It comes from the admin menu for now.
- **The admin menu can put a working car near the player.** It is locked: its lock has to be picked to get in, and then it can be started and driven.
- **Working cars can be driven**, with touch and with mouse and keyboard.

## Admin site

- A website of its own, at zombies-admin.foxxed.dev, for changing the game's attributes. It is not the Admin menu inside the game.
- It has sliders for all aspects of every weapon, and a place for the stats of every type of zombie. More areas can follow.
- Tabs at the top switch between the types of weapon, so only one type shows at a time. Zombies show their model.
- Every card starts collapsed, showing only bars with its stats.
- **Every decoration and world object can be seen in one place there, in groups**, and different versions of each can be made. Weapons are not part of this.
- **A map there shows in red which areas had a design pass by hand** (Mark, 2026-12-24).
- New models and decorations need not be added to the whole map. Mark is narrowing the game to a smaller part of the real world with more made by hand.

## Size and speed

Mark tuned these by eye. Do not change them as a side effect.

- Furniture, with rugs and paintings, is 21% bigger than first built. Twice it looked too small to Mark, and grew by 10%.
- **Everything has about the same scale.** Mark asked for this in first person, "for now". People and furniture are drawn at about 1.2 times life size and cars at about 1.3. Real places are drawn at 1.4 (`WorldMap.SCALE`; the number is our choice), so rooms stay a little roomy to move and fight in. They were 2.2, which was tuned for the view from above.
- The player and zombies are 10% bigger and 10% slower than first built. Mark wanted both changed together. He later made zombies alone 10% faster again, and then both another 10% bigger, at the same speed.
- **Doorways are a natural width** for the people who walk through them (`WorldMap.DOOR_WIDTH`). Mark wants doors that open and close later.
- **Ceilings must not feel low.** Mark found them low in first person and asked for higher ones: about 12% more everywhere (`MapChunk.WALL_HEIGHT`), and a high one of its own for the hall of a church. The numbers are our choice.
- The player's body turns 20% faster than first built.

## How we work

- Changes start in the repo and go through a pull request. Merging one builds the game and puts it live.
- The game and the backend live in one repo, in `frontend/` and `backend/`.
- Files are grouped by what they are about, and the docs say where each kind goes ([folders.md](folders.md)).
- SQLite is the backend's storage for now.

## Our own choices

Made while building, and mentioned to Mark, who has not ruled on them:

- On hills, a street is as high as the land under its middle line and level from side to side. A building stands level, at the height of the street beside it, or of the land under its middle if there is none, and each building in a row has its own floor. The ground is flattened around buildings, and walls reach down where it falls away. Heights are as much bigger than life as everything else (1.4 times). Outside the United States the world stays level.

- The full map has north up, unlike the minimap, and an arrow for the player, as they are not always in its middle. Two fingers or the wheel zoom, and a "Find me" button comes up once the player is far from the middle. It pauses the game for someone alone. With friends the game goes on, and being hit closes the map.
- Buildings are siding, brick, stucco or concrete blocks outside, by their kind and place, and one color of paint with baseboards inside. Kitchens and foyers have tiles or boards, bathrooms small tiles, and bedrooms carpet or boards.
- In first person a button fires, instead of a stick that aims. Look speed goes from 40% to 250%, for thumbs and the mouse alike, and each device remembers it. Shots go up and down with the crosshair, and with thumbs they snap to a zombie 3.5 degrees beside it. The player can turn all through a swing there, because a view that locks up feels broken. **How far you see before the fog is a slider in the settings** (Mark, 2026-12-24). It goes from 30 m to 1 km, starts at 500 m, and each device remembers it. Past about 64 m the far view is what is seen: plain buildings, roads, land and trees, without fences, cars, poles or zombies, and without shadows.
- Ctrl is pressed once to crouch and again to stand up, not held, because Ctrl and W together close a browser's tab. Sprinting gets up too. A crouch is about half a meter lower and half as fast. Zombies see and hear a crouching player as well as a standing one, and a crouch does nothing for accuracy, except that walking slowly spoils it less.
- A jump goes 0.75 m high, takes 0.62 seconds and costs no energy. It gets the player over nothing: fences and furniture still stop them. Phones have a button for jumping and one for crouching, left of the fire button.
- Aiming down the sights: hold the right mouse button, or tap a button left of the fire button to bring the gun up and again to bring it down. It takes 0.18 seconds. The player walks at 60% speed and cannot sprint. Things look 1.35 times nearer with a pistol and 1.8 times with a rifle, and looking around is as much slower. Shots do not snap to zombies for thumbs there, as that would undo the sway. The crosshair goes away, and shots land where the sights point. A reload or a hit that staggers lowers the gun until it is over. On a phone, pressing sprint or taking something else in hand lowers it for good.
- Sway moves the gun on the screen and leaves the view still. It drifts slowly, at most this many degrees from the middle: Ruger 0.35, Glock 19 0.6, M1911 0.7, Bobcat 0.8. A head 10 m away is about 0.75 degrees from its middle to its edge. Walking makes it up to twice as far, and lost arms twice.
- Power poles stand along one side of every ordinary street, about 30 real meters apart, and are 12 m high. They are weathered wood with three cables at the top and three lower ones. About three in ten have transformers. They stop people and not bullets, and cables stop nothing. No cables run to the houses yet.
- Changes on the admin site count once they are saved, and for each player from their next run. Only Mark can sign in.
- Zombies that hear a shot walk to where it was fired, and chase only once they see the player. Sound goes through walls.
- A zombie sees 65 degrees to either side of straight ahead: a standard one 12 m far, a crawler 17.5. That is less than the quietest gun is heard. Outside that it notices the player only when they touch. Every weapon reaches it before that. How a player moves makes no noise, so sprinting up behind one works as well as walking. Idle ones stand still and only now and then turn to look another way. How wide and how far each type sees can be changed on the admin site.
- Once a zombie is chasing, it never gives up.
- A zombie counts as encountered once it has been on screen in the open or in the player's building, or has come after the player. From then on the minimap shows it whenever no wall is between it and the player's eyes, even behind their back, up to 43 m away.
- Three in ten dead zombies can get up. They stir when the player is within 3 to 6.5 m and in plain view, up to 1.5 seconds later, and take 2.4 seconds to stand. Shots do not wake them, and lying bodies cannot be hit. One that is getting up can be, but does not stagger.
- Dead zombies lie outdoors and in buildings of every kind. None sit on the north side of a wall, where the camera could not see them.
- Water blocks walking, but bullets fly over it. Roads and paths cross water as bridges.
- **Water lies in the land**: a little below its banks, at one level for a lake and down the valley for a river. Rivers, lakes and canals are deep, and stop people, zombies and cars at the bank. Nobody swims and nothing floats.
- **Streams and ditches can be waded** by people and zombies, knee deep, at full speed. Under a road or path that has no bridge a stream runs in a pipe that is not drawn.
- **Bridges come in four kinds**, picked from what the map says and how long they are: a wooden footbridge for paths, a concrete slab under 16 m, concrete beams on piers, and for some of those between 26 and 150 m a painted steel truss. Motorways and main roads are never trusses. A road is a bridge where the map says so, and where it crosses deep water anyway.
- A bridge's sides keep people and cars on it, so nobody jumps or falls off. Where there is room to walk under a bridge, people can; where there is less than 2.4 m, its end is closed. Bridges have no sidewalks of our making.
- Not every house has a driveway: about one in eight with room for one goes without, and so do those the map already gives one. Three in five are light concrete slabs and the rest asphalt. They are empty: cars stand in the garage.
- A house with no small building that a driveway can reach, and no room for a garage inside, gets no driveway. A small building at the back that no car can reach is a shed. Blocks of flats have garages only where the map shows small buildings by them.
- Half the garage doors are closed. Nobody opens or closes them. A closed one stops people, bullets and zombies' sight, and the way in is through the house or a side door.
- Cars in garages are never crashed, but as old and rusty as those on the street. The clean models are kept for vehicles that drive. One in four of the garages for one car is empty, and about one in seven of those for two. Sports cars are commoner there than on the street.
- About one in seven standalone houses with room for a backyard goes without, and semi-detached houses get none. Of the yards, two in three have a fence, four in five a patio or a porch, two in five a garden and one in five a pool, where there is room. A yard with none of these gets a fence.
- Backyards get a back door in the house, and patios often a table and chairs. Fences are boards, white pickets or chain link, neighbors share the one between them, and each has a gate that stands open, so nobody is shut in.
- About half the pools have gone green. Pools stop people but not bullets, like water. Nobody can swim, and gardens cannot be harvested.
- Bushes, tufts and flowers are only for show: people, bullets and zombies' sight pass through them. Bushes are likelier beside houses, never before a door.
- Leaves of trees hang above head height, so that they do not hide zombies. Bullets and zombies' sight pass through them.
- Trees stop bullets. Fences stop people but not bullets.
- Cars stop people and bullets, but shots pass over a hood or a truck's bed, and zombies see over them. They stand only on streets and in garages, never on a crosswalk, and cannot be driven or blown up. Their trunks are to be looted.
- Ammo is unlimited for now; reloading only costs time. Mark's [weapon plan](weapons.md) replaces this with ammo that has weight and cost. An empty hotbar slot cannot fire.
- Dead zombies in a closed building are hidden like the living ones, because some of them get up.
- Shops, offices, schools, warehouses and big blocks of flats have flat gravel roofs with a low wall round them. Houses, churches, sheds, garages and small blocks of flats have pitched ones.
- A house that is one plain rectangle gets a gable across its roof, at the front door if it can. Only the smallest, and sheds and garages, go without.
- Roofs are of shingles, slates or clay tiles, in muted colors picked by the place. They fade away as the player goes in.
- No gable faces north, where it would hide a player behind the house. That end slopes back instead. Churches are the exception.
- Zombies use stairs, both ways. Bullets pass over stair railings.
- Inside a building, only the floor the player is on is shown.
- **Buildings have no floor limit** (Mark, 2026-12-25: "there should be basically no floor limit"). A building has as many floors as the real one, from outside, from far away and inside, and every floor can be climbed. Parts of a house that have only a ground floor stay low.
- A female zombie has 18 health and a male 35. She is also drawn 6% shorter.
- A fat male has 70 health and a fat female 45: four and three hits from the M1911. About one zombie in five is fat. They are as fast as the others.
- One zombie in 27 is muscular. The man has 140 health and the woman 100: eight and six hits from the M1911. They hit for 42 and 36, so one hit to the head or two to the torso kill, and wind up about as fast as a standard zombie. They always run, at 7.0 and 7.4 m/s, so a player who walks (5.4) is caught and one who sprints (8.6) gets away. They walk at 4.0.
- One zombie in 22 is a crawler. It has 12 health: two hits from the Bobcat, one from anything else. It hits for 30, so one hit to the head or two to the torso kill. It runs at 8.2 m/s, just under the player's sprint, and one in three gallops at 9.8, which nobody outruns. There is only one, neither man nor woman. It runs to noises too.
- Detection radius, in meters: fat man 6.5, fat woman 7, man 7.5, woman 8, muscular man 11, muscular woman 11.5, crawler 14. It follows how fast the type runs. All are less than the 18 m from which the quietest gun is heard.
- 15% of standard zombies run, at about 4.7 m/s, and 8% of fat ones, at about 3.9. Whether one does shows only once it is after the player: to a noise they walk.
- The player starts with the Bobcat. It kills a male zombie in four hits and a female in two. The M1911 takes two and one. The Glock 19 takes three and two, and a full one kills the most before reloading. Ammo type does nothing yet.
- The Ruger 10/22 does 12 damage to the Bobcat's 9: a male zombie takes three hits instead of four, and a female two with either. It holds 10 rounds, has a standing accuracy of 9, and fires and sounds like the Bobcat. It comes only from the admin menu.
- During a reload the grip leads the muzzle into the turn. The wrist yields when the magazine seats, then the slide or bolt handle springs forward ahead of the hand. These parts stay fixed during a shot.
- Default reloads take 1.6 seconds on the Bobcat, 1.7 on the Glock 19, 1.8 on the M1911 and 2.0 on the Ruger 10/22. The admin site can change them.
- A rifle takes 5x2 cells, so of what can be worn only a backpack has room for one. It is held at the shoulder, and across the chest while sprinting until the player shoots.
- Zombies hear the Bobcat from 18 m, and the other two pistols from 25 m, because a .22 is quieter.
- From above nobody can aim up or down, so shots are meant for the top of the chest and hit the head when they stray up enough: about one in six from the M1911 at 4 to 10 m. A shot never misses by going over a zombie. In first person the crosshair decides. A headshot draws more blood; nothing else shows it. Melee has no headshots.
- Accuracy goes from 1 to 10 and sets how far a shot can stray to any side of the aim; at 10 it never does. Mark had misses made 10% stronger, by how far shots stray and not by the guns' numbers. Standing, the Bobcat has 5, for its short barrel, the M1911 6, the Glock 19 7 and the Ruger 9: none misses up close. Moving, they have 1, 1.5, 2.5 and 4. The change takes about a quarter of a second to set in and a third to wear off, and walking slowly spoils the aim less. Sprinting is no worse than walking. Shots stray as far on a phone as on a computer; only the drawing of the crosshair differs.
- Recoil moves the view and with it the aim, and settles back by itself in about half a second, so quick shots climb. Pulling the aim back by hand works too. Up and sideways, in degrees: Ruger 0.5 and 0.2, Bobcat 1 and 0.4, Glock 19 2 and 0.6, M1911 3 and 0.9. Down the sights the jump looks as big on the screen, so it is smaller in degrees. Lost arms do not add to it.
- A swing is started the way a shot is, in both touch styles, and holding on swings again after each recovery. Once the strike starts, the player cannot turn until it is over, and the player walks slowly throughout.
- Energy does not refill during swings. A player who runs out must rest before swinging or sprinting again.
- Thirst and hunger run down with time, a full bar in 25 and 40 minutes. For now nothing happens when they are empty. Water bottles, bandages, bandaids, cans of beans and bags of chips are separate items with pixel-art pictures; finding them in the world is not decided yet.
- Reloading the page carries on with the same health, energy, thirst and hunger. A new run after dying, or going to another place, starts with all four full.
- The four bars stand in one row on phones, and in two rows of two on screens that are less wide, where the gun panel is in the way.
- The hammer is heard from 12 m, and only when it hits a zombie; a swing through the air is silent.
- Guns stagger zombies only to break off an attack, for a moment.
- Any hit breaks off a zombie's attack until its claws land: a shot as well as a blow. Its strike misses a player who has stepped back or aside, or is behind a wall.
- When a zombie hits, the edges of the screen turn red for 0.6 seconds, most on the side it came from. In first person the view jerks with the body too. The camera above does not shake.
- A staggered player is pushed back, loses the swing, and cannot attack, reload or sprint until it is over. For 0.7 seconds after that, more hits hurt but do not stagger, so that a crowd cannot hold the player for good.
- Damage, attack time and stagger: woman 8, 0.9 s, 0.4 s; man 13, 1.2 s, 0.5 s; fat woman 18, 1.5 s, 0.65 s; fat man 26, 1.9 s, 0.8 s. The staggers were about 0.15 s shorter, and Mark did not notice them. Slower is only about the attack: they walk as fast as before.
- A melee weapon's power is on the guns' scale, and also sets how far a zombie that lives is pushed. The hammer's is 3.3, which keeps it as it was.
- The pocket knife does 7 damage: five hits for a male zombie, three for a female. A swing takes 0.4 seconds to the hammer's 0.9 and under half the energy, but its hits stagger and push much less. It is heard from 6 m and takes one cell.
- The hammer does 20 damage: two hits for a male zombie, one for a female. Blunt weapons stagger for longer; sharp ones can hit three zombies a swing instead of two.
- An item given in the admin menu is worn or goes in the hotbar if a slot for it is free, or else in the first room there is. A weapon that gets a slot is taken in hand. When all is full, nothing is given.
- Protection of what is worn adds up, so a new run starts with 4%. The backpack and vest protect from nothing, and are found or come from the admin menu. That they hold 5x5 and 4x2 cells, and how much each takes when carried, are our numbers.
- **Gear that is taken off keeps what is in it.** Its things cannot be reached until it is worn again. It can be carried in the hands or in other gear, but nothing goes inside itself.
- The inventory pauses the game for someone alone, and dims it so that the slots can be read. Dropping one thing on another swaps them, and if the other is too big for the place left, it goes where there is room. A thing cannot be dropped on two others at once.
- A long thing turns by itself while dragged over a place where it only fits that way. In a slot, size and turning do not matter.
- The penalties come only when a limb has nothing left, not bit by bit. Half the swing speed means a swing takes twice as long, and guns count as having half their accuracy number. The Health tab says so below the empty bar.
- Arms and legs with nothing left are not hit any more, and the other parts get hit instead, in the same proportions. Damage beyond what a part has left is lost.
- Each part of the outline goes from pale through yellow to red as it is hurt, and dark when nothing is left. The health bar at the top of the screen shows all parts together, out of 140. It empties at once when the player dies.
- Picking an empty slot leaves the hands empty. There is no way yet to throw anything away.
- Changing guns breaks off a reload. An empty gun reloads by itself when taken in hand.
- Shops, offices, schools, churches and blocks of flats get rooms too, because most buildings downtown are not houses and stood empty. Sheds and garages stay one space.
- In apartment buildings every floor is the same, wings too. About a third have two-bedroom homes as their standard, and the rest one-bedroom ones. Under 200 m² there is one home on each floor. Hotels and dormitories are laid out the same way for now.
- A clinic inside a school, church or home does not turn that building into a clinic.
- Family rooms are furnished like living rooms. A big house may have one of each, so at most two rooms with a couch and a TV.
- The most of each kind of room in a house, in `HouseRules.LIMITS`, is Claude's choice, and so is where stools and round tables stand.
- **Sight and bullets go through windows, both ways** (Mark, 2026-12-24). Claude's choices: boards stop both, blinds and stained glass stop sight but not bullets, and nobody climbs, hits or claws through one. Shot glass does not break yet. Most houses have either curtains, blinds or bare glass; about one window in ten is smashed and one in fourteen is boarded up. Which ones is the same in every run.
- Areas you leave are emptied of zombies and filled again when you return.
- The 10% more zombies covers streets, buildings and the dead ones lying about. The limit on how many are there at once went from 45 to 50.
- Only working cars open interactions so far. The wrecks on the street and all doors stay as they were. Both minigames can also be tried from Minigames in the admin menu.
- A lock pick works from the hands or a pocket, and is not used up. Working cars have locks of level 2, and each its own. The key is in the car.
- A working car stands on the street if there is one near, and can be any of the five kinds, in a color by chance. Once unlocked it stays so. The engine keeps running after the player gets out, and nothing turns it off yet.
- A player in a car is not drawn, and zombies can still hurt them through the driver's door. Being hit does not throw them off balance there, and they cannot shoot, swing or reload.
- With thumbs, a car goes where the left stick points on the screen, faster the further it is pushed. The sprint button becomes the brake, and held on, reverse: then the tail goes where the stick points. With keys, W and S are the pedals and A and D turn the wheel, whichever way the car stands.
- Top speeds are 17 (minivan), 18.5 (pickup), 19 (SUV), 20 (sedan) and 25 m/s (sports car). A sprinting player does 8.6. Heavy cars lose less speed when they hit a zombie.
- Running over zombies does 7 damage for each m/s above 4, so 9 m/s kills a male zombie, 14 a fat one and 24 the strongest. Slower cars only shove them aside. Friends are not hurt.
- Crashing costs speed but hurts neither the driver nor the car. Walls, trees, wrecks, fences and water stop it. There is no fuel.
- Zombies hear a car that moves from 20 m.
- The driver sees the road from the seat, with a dashboard and a steering wheel that turns, but no hands yet. Pushing the stick up drives, to the side steers, and down brakes and then reverses. The other thumb or the mouse looks around, and the view goes back to the road 1.2 seconds after. Watching a friend after dying is through their eyes too, but level. The player can only get out below 2.5 m/s.
- The game goes on around an open interaction, and the player stands still and can be hurt. A hit does not close it, but dying does.
- Locks have five levels, from two pins to six. Higher ones also want the wrench and the pins more exactly, and from the third on the pin to lift is not marked until the pick finds it. A pick that slips drops every pin but does not break.
- The car key has no levels. It is held at START for 0.7 seconds, and springs back to ON when let go sooner.
- The pick-one-of-three upgrades went when waves did. They could come back in another form.
- The restart screen appears 1.3 seconds after the player dies, once the body is down. R restarts at once.
- Turning right round takes about a fifth of a second, and less while shooting. The speed is Mark's, under [Size and speed](#size-and-speed). A shot goes where the player aims at once, even if the body is still turning.
- Sprinting pulls the gun in to the chest until the player shoots.
- Bodies stay for 20 seconds and then sink away, with at most 20 lying about.
- The small menu has two buttons, Back to game and Settings, and dims the game a little. The gear opens it on a computer too.
- The small menu and the settings pause the game for someone alone, as the inventory does. A tap on the game or Escape goes back to the game from either, without stopping at the menu on the way.
- Losing the mouse any other way, such as by switching windows, opens the small menu too.
- "Clear zombies" in the Admin menu leaves no bodies.
- What a building is made of changes on the screen at once. Its type changes with the next run, as other walls would have to move under people's feet, and a button starts one there. After stepping outside, the menu stays with the building just left, so that its walls can be seen while picking.
- Only a device that opened a link from the admin site can save changes to buildings, because they count for everyone from then on.
- The outside can be siding, brick, stucco or blocks. The map's wood, metal and plastic count as siding, and its concrete and stone as blocks.
- Blood is red, and stays on the ground for 14 seconds. The pool under a body stays as long as the body. A shot sprays out of the zombie's back. A blunt blow bursts wide and coarse, and a sharp one throws a fine arc along the swing. A death spatters all the way round.
- Blood nearly stands still for the moment a melee blow lands, along with the swing. A player who is hit bleeds a little too, whatever the health lost.
- Lane lines have North American colors everywhere: yellow between the two ways, white between lanes. Side streets get dashes down the middle and bigger ones two solid lines. Lines stop at junctions and crosswalks. Alleys, driveways and car parks have none.
- Curbs run along every street, highways too, but not along alleys, car parks and driveways. They are lowered where a sidewalk, path or driveway comes out. They are only drawn: nobody trips on them, and cars drive over them.
