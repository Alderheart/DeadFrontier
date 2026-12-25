# Dead Frontier sound sources

The downloaded samples in [the mix](../frontend/audio/) come from the Free Firearm Sound Library and the [CC0 Public Domain Sounds archive](https://github.com/lavenderdotpet/CC0-Public-Domain-Sounds/tree/f2b6264f9ab89fabc266914c3654685d68c5a39b). The [archive license](https://github.com/lavenderdotpet/CC0-Public-Domain-Sounds/blob/f2b6264f9ab89fabc266914c3654685d68c5a39b/LICENSE) is [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). It permits commercial distribution and modification without attribution. No royalties are required. This covers the source audio listed here.

The file names below use the original numbering. The firearm recordings are WAV files. The other sources are Ogg files. The game ships edited mono mixes at 24 kHz. Edits include trimming, filters, pitch changes, layering, short reflections and level adjustment. The wind gust and engine loop were synthesized for the game, along with the bass and harmonics under each shot, low impacts and the air in a swing.

## Gunfire

The shots use Ben Jaszczak’s [Free Firearms SFX Library](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary/tree/beb2f4041f3d6740fa0aeaf0e71159bd65a78c1b/Master%20Tracks), released under [CC0](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary/blob/beb2f4041f3d6740fa0aeaf0e71159bd65a78c1b/LICENSE). The [recording log](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary/blob/beb2f4041f3d6740fa0aeaf0e71159bd65a78c1b/Master%20Sheet.xlsx) lists the weapon, microphone position and action for each track. The table gives the main shot in each mix, counting shots from one within each track.

| In game | Recorded weapon | Main shots in playback files 1, 2 and 3 | Additional tracks |
| --- | --- | --- | --- |
| Beretta 21A Bobcat | Ruger Mark III, a .22 semiautomatic pistol substitute | R_32 (1), R_34 (1), R_35 (2) | R_31, R_12 |
| Ruger 10/22 | Ruger 10/22, .22 rifle | Q_30 (1), Q_32 (1), Q_32 (2) | Q_0, Q_1, Q_9 |
| G19 | Walther PPQ, a 9mm striker-fired pistol substitute | X_39 (1), X_39 (2), X_41 (3) | X_38, X_40, X_32, X_11 |
| M1911 | 1911, .45 pistol | A_42 (1), A_42 (2), A_41 (1) | A_35, A_36, A_37, A_11 |

Each shot mixes a separate discharge with the corresponding weapon’s action and other microphone perspectives. The edited sounds also include bass reinforcement and reflections tuned for each gun.

## Other sounds

| Source folder | Original samples | Used for |
| --- | --- | --- |
| `warfork-cc0/sounds/world` | `ft_step1` through `ft_step3` | Shoe movement on all surfaces |
| `100-cc0-sfx-2` | `sfx100v2_footstep_wood_01` through `_04`, `sfx100v2_hit_01`, `sfx100v2_hit_02` | Floors and body impacts |
| `75-cc0-breaking-falling-hit-sfx` | `bfh1_hit_06` | Body impacts |
| [Kenney Impact Sounds](https://github.com/lavenderdotpet/CC0-Public-Domain-Sounds/blob/f2b6264f9ab89fabc266914c3654685d68c5a39b/kenney_impactsounds/License.txt) | `footstep_carpet_000` through `_004`, `footstep_snow_000` through `_002`, `impactSoft_heavy_000` through `_002`, `impactSoft_medium_002`, `impactWood_heavy_001` | Steps, hits, falls, car doors and magazine insertion |
| [Kenney RPG Audio](https://github.com/lavenderdotpet/CC0-Public-Domain-Sounds/blob/f2b6264f9ab89fabc266914c3654685d68c5a39b/kenney_rpgaudio/License.txt) | `cloth2` through `cloth4`, `dropLeather`, `doorClose_4`, `handleSmallLeather`, `handleSmallLeather2`, `knifeSlice2`, `metalClick`, `metalLatch` | Movement, inventory, weapons, locks, car doors and impacts |
| `25-CC0-mud-sfx` | `mud_02` through `mud_04` | Sharp and blunt hits |
| `80-CC0-RPG-SFX` | `lock_01` through `lock_03` | Reloads and unlocking |
| `80-CC0-creature-SFX` | `breath`, `grunt_01`, `monster_03`, `monster_04`, `monster_07` | Zombie calls |
| `80-CC0-creature-sfx-2` | `breath_02`, `monster_08`, `monster_16`, `monster_19` | Zombie calls |
