# Weapons

Mark's plan for weapon categories and progression, from 2026-12-23. **Most of it is not built yet:** the game has three pistols, the Beretta 21A Bobcat, the M1911 and the Glock 19, one rifle, the Ruger 10/22, and two melee weapons, a pocket knife and a hammer. Ammo is unlimited. Each category fills a niche, so a new weapon should keep both the strengths and the downsides of its own.

## Categories

| | Good at | Bad at | Range | Noise | Magazine | Ammo |
| --- | --- | --- | --- | --- | --- | --- |
| **Pistols** | All-round use, stealth | Damage, crowds | Short to medium | Can be modified to be the quietest gun | Smaller | Light |
| **Melee** | Single takedowns | Crowds, generally | | Less than any gun; blunt makes more than sharp | | None; uses the energy bar |
| **Shotguns** | Crowds: one shot can take down several | Anything not close | Close only | Very loud. Most cannot be suppressed, and those that can are still loud | Generally low | Relatively easy to carry |
| **Rifles** | Accuracy, decent against crowds | Tight spaces, for some larger ones | Up to long | Loud, can be reduced | Large | Expensive and heavy |
| **SMGs** | Crowds, by fast fire | Stopping power, same as pistols | | Loud, but can be suppressed to be quite stealthy | Usually high, but empties quickly | Same as pistols: cheap and easy to carry |
| **Snipers** | High damage to one target | Crowds; cannot be used while moving | Further than the rest, as the map zooms out | Loud | Low | The most expensive and heavy |
| **Machine guns** | High damage, crowds, fast fire | Staying quiet | Reasonably accurate at medium | Very loud | High | Same as rifles: expensive and heavy |

What the table cannot say:

- **Pistols** are the player's bread and butter. The cartridge decides the trade: a reasonable amount of ammo, or decent stopping power.
- **Rifles** handle crowds because their larger bullets go through bodies. The Ruger 10/22 is a small one: it fires the Bobcat's .22 LR, so it is quiet and light on damage for a rifle.
- **SMGs** are a hybrid of rifles, shotguns and pistols.
- **Snipers** zoom the map out while in use, so the player sees further. They are usually accurate.

## Progression

| When | What appears |
| --- | --- |
| From the start | Melee, and pistols, the mainstay |
| Early game | Shotguns and rifles |
| Mid-game | SMGs, snipers and machine guns |

There will be a progression system that decides what "early" and "mid-game" mean. Mark has not designed it yet.

Players can find weapons and ammo, and also buy them with a currency, which does not exist yet.

### Pistol tiers

Weakest first. Mark placed the Bobcat. The other two follow hits to kill, as a default he has not ruled on and can change.

| Tier | Pistol | Why it is there |
| --- | --- | --- |
| 1 | Beretta 21A Bobcat, .22 LR, 7 rounds | Mark wanted a starter that is cheap, common and easy to find. Weak, but heard from less far away than the others |
| 2 | Glock 19, 9mm, 15 rounds | Kills a male zombie in three hits instead of four, and has twice the magazine |
| 3 | M1911, .45, 7 rounds | Kills a male zombie in two hits and a female in one |

### Melee tiers

Weakest first. Mark placed both.

| Tier | Weapon | Why it is there |
| --- | --- | --- |
| 1 | Pocket knife, sharp | The second weapon every run starts with. Little reach and damage, but fast and quiet |
| 2 | Hammer, blunt | Kills in fewer hits, reaches further and staggers for longer, but slower, louder and more tiring |

## What the game still needs

| The plan needs | Today |
| --- | --- |
| Ammo that runs out, with weight and cost | Ammo is unlimited. `ammo_type` is stored but does nothing, and nothing has a weight or a price |
| Suppressors and other modifications | None. Noise is `hearing_range` on each gun, which a suppressor could lower |
| Range | Standing and moving accuracy make far shots miss more, but a hit does the same damage at any distance, and every gun reaches 30 m |
| Bullets that go through bodies | A shot stops at the first thing it hits |
| Several pellets a shot, for shotguns | One ray a shot |
| Stopping power | `power` throws the body of a killed zombie. It does nothing to a living one: a shot of any power only breaks off an attack. A melee weapon's `power` also pushes back a zombie that lives |
| More melee weapons | Only the pocket knife and the hammer. A new one needs its damage, power, length, weight, speed and damage type; timing, reach, cost and stagger follow from those (`melee_weapon.gd`) |
| Large guns being awkward indoors | Every gun handles the same everywhere |
| Zooming out, and not firing on the move, for snipers | Neither. Zooming out also changes where zombies may spawn unseen: see "Where the player is drawn" in the [game guide](game-guide.md#if-you-change-this-check-that) |
| A progression system | None |
| Weapons and ammo to find | The player starts with the Bobcat and a pocket knife. Pistols, knives and hammers can be found in furniture and trunks: see [looting.md](looting.md). Rifles and ammo cannot |
| A currency, and somewhere to buy | Neither |

## Not decided

Ask Mark when the work reaches one of these. Do not guess.

- How many pistol tiers there are.
- How the progression system works. Mark will design it.
- What the currency is, how it is earned, and where things are bought.
- Whether modifications such as suppressors are found and bought too.
- What too much weight does to the player. Mark has put this off until later.
- What else should set blunt and sharp apart. For now blunt staggers for longer, and sharp can hit one more zombie.
