# Wild SEAcrets: Grand Prix

Two events with one animal from each of the 8 groups. Made for Godot 4.8. Art
and sounds are placeholders.

- **Race**, seen from above, on the "Track Example" from the design slides.
- **Long jump**, seen from the side, with the rules from the design slides.

## Run it

1. Open Godot 4.8. In the Project Manager choose **Import**, pick this folder, then open the project.
2. Press **F5**.

The game runs full screen at 1920x1080. The main screen asks for the race or the
long jump. Then you pick your animal, with the mouse or the keys. F11 switches
between full screen and a window. Esc always goes back one screen, and quits
from the main screen.

| Key on the pick screen | What it does |
|---|---|
| Arrows or 1 to 8 | Pick your animal |
| M | Race only: change the weather and race length |
| Enter | Start |
| 0 | Watch the AI |

## Race

| Key in the race | What it does |
|---|---|
| Arrows or WASD | Drive |
| Shift | Sprint (uses stamina) |
| T | Speed x1, x2, x4 |
| C | Close camera or the whole track |
| G | Show the original track drawing under the race |
| R | Same race again |
| Esc | Back to the pick screen |
| 1 to 8, 0 | While watching: follow an animal, or the leader |

Primates grab a green rope by running past its first tree. Gliders launch by
passing close to a brown post. Both happen on their own when you are near.

## Long jump

1. Press **Space** to start running.
2. Tap **Space** each time a blue circle is inside the green box. A perfect tap makes you faster. Any other tap costs 5% speed.
3. The last 3 metres are in slow motion, for up to 6 seconds. Move the **mouse** until the white line is on the yellow line, then **click** to jump. Without a mouse, hold **Up** or **Down** to aim, then press **Space**.

You get 3 jumps and the best one counts. If two animals tie, the next best jump
decides. When the slow motion ends the animal jumps with the angle you have. If
you never moved the line, the jump is a foul. **R** starts again.
While watching the AI, **T** changes the speed.

    distance = longest jump of the group x run-up x angle

Within 5 degrees of the best angle the angle scores 100%. After that it loses
10% for every 5 degrees.

| Group | Best angle | Longest jump | In the air |
|---|---|---|---|
| Agile land | 35 | 12 m | |
| Heavy land | 35 | 8.4 m (70%) | |
| Primates | 35 | 9 m (75%) | |
| Crawling bugs | 50 | 12 m | Opens its wings and glides |
| Fishes | 40 | 12 m | |
| Flying | 20 | 12 m | Glides |
| Gliders | 50 | 12 m | Glides |
| Hoppers | 20 | 13 m | |

All these numbers are at the top of `scripts/long_jump_rules.gd`. `AIM_TIME` is
the length of the slow motion, and `JUMP_SLOWER` is how slowly the jump is shown.
The AI's mistakes are set there too. With a perfect 12 m you beat the AI about half the time,
because the frog can reach 13 m.

## The animals

| No. | Group | Animal | Feels like |
|---|---|---|---|
| 1 | Agile land | Clouded Leopard | Fast on straights, slow to speed up after a corner |
| 2 | Heavy land | Malayan Tapir | Fastest on straights, wins every shove, slow to turn |
| 3 | Primates | Siamang | Slowest on foot, takes the rope shortcuts |
| 4 | Crawling bugs | Atlas Beetle | Best push and best turning |
| 5 | Fishes | Betta (Aqua Suit) | Average, fast in puddles, best in rain |
| 6 | Flying | Rhinoceros Hornbill | Same speed everywhere, pushed around by wind |
| 7 | Gliders | Colugo | Slow on foot, flies from post to post |
| 8 | Hoppers | Malayan Horned Frog | Moves in jumps, no grip while in the air |

## What the race physics does

120 steps a second, in metres, seconds and kilograms (`scripts/racer.gd`).

- **Push:** strong when slow and weaker when fast, like real muscles. Top speed is where push and drag balance.
- **Grip:** builds as the body slips sideways, peaks, then slides. Pushing, braking and turning share the same grip.
- **Air:** drag uses the real air speed, so head wind, tail wind, side wind and slipstream all matter.
- **Ground:** rain wets the track in small tiles. The racing line dries first. Puddles and grass drag you back.
- **Height:** hops, glides and rope swings use gravity.
- **Contact:** heavier animals push lighter ones aside.
- **Stamina:** full effort drains it, and tired animals push less.
- **Track limits:** cutting the inside of a bend adds 1.5 s.

## Change the race balance

All the numbers are in `scripts/animal_data.gd`. `top_speed` is the main one.
After a change, run the balance test from the slides (it needs no window):

    godot --headless --path . -- --sim

It races 1 dry lap, 1 wet lap, and 20 laps of changing weather, then prints how
far apart the groups are. The goal is 1 to 2 seconds a lap. To try a number
without editing the file:

    godot --headless --path . -- --sim --set=glider.top_speed=23

Result of the last test, average seconds a lap (32 dry races, 32 wet races and
4 long races, all AI):

| Animal | Full dry, 1 lap | Full wet, 1 lap | Changing weather, 20 laps |
|---|---|---|---|
| Clouded Leopard | 49.1 | 51.6 | 49.0 |
| Malayan Tapir | 49.8 | 52.2 | 49.3 |
| Siamang | 48.7 | 51.3 | 49.8 |
| Atlas Beetle | 49.5 | 52.1 | 49.4 |
| Betta (Aqua Suit) | 49.8 | 50.4 | 48.7 |
| Rhinoceros Hornbill | 50.2 | 51.5 | 49.2 |
| Colugo | 49.8 | 51.9 | 49.5 |
| Malayan Horned Frog | 49.8 | 52.0 | 49.9 |
| **Fastest to slowest** | **1.5** | **1.7** | **1.3** |

Inside the long race, the rain part is the widest at 2.2 s a lap.

## Files

| File | Job |
|---|---|
| `scripts/main.gd` | Moves between the screens |
| `scripts/main_menu.gd`, `scripts/pick_screen.gd`, `scripts/page.gd` | Main screen, pick screen, and the base they share |
| `scripts/long_jump_rules.gd` | Long jump numbers, scoring, and the AI |
| `scripts/long_jump.gd` | Runs the long jump: steps, keys, mouse, camera |
| `scripts/long_jump_stage.gd`, `scripts/long_jump_hud.gd` | Long jump scenery and screen info |
| `scripts/jumper.gd`, `scripts/side_art.gd` | Placeholder animals seen from the side |
| `scripts/sounds.gd` | Placeholder sounds |
| `tracks/track_example.gd` | The track: centre line, puddles, ropes, posts |
| `scripts/animal_data.gd` | The speed table |
| `scripts/racer.gd` | Physics of one animal |
| `scripts/driver_ai.gd` | AI driver, uses the same controls as the player |
| `scripts/track.gd` | Track shape, racing line and drawing |
| `scripts/weather.gd` | Rain, sun, wind, wet track |
| `scripts/race.gd` | Runs the race, contact, camera, keys |
| `scripts/balance_sim.gd` | The balance test |
| `scripts/animal_art.gd` | Placeholder animals seen from above, to be replaced by sprites |
| `scripts/hud.gd`, `scripts/scenery.gd`, `scripts/surface_view.gd`, `scripts/shapes.gd` | Screen info, trees, wet track look, smooth drawing |

## Guesses to check

- The drawing shows no race direction. This uses clockwise. Set `"reversed": true` in the track file to flip it.
- The size is a guess too: a 14 m wide track and a lap of about 1,015 m.
- The hopper is a Malayan Horned Frog.
- Pit stops and substitutes are not in yet.
- Long jump: the Atlas Beetle has wings, so it jumps like a flying bug. A bug with no wings, like a centipede, would only reach 1 m.
