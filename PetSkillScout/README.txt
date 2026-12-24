PetSkillScout 2.8.1 - WoW: Forever (Interface 16001)
Hunter companion atlas: teaching beasts for pet skills, rare tameable beasts,
your active pet's abilities and stable pets.
UI languages: English, Ukrainian, Polish, German, French, Italian, Spanish.

INSTALL
1. Unzip so this file exists:
   World of Warcraft/_forever_/Interface/AddOns/PetSkillScout/PetSkillScout.toc
   (The beta used _classic_beta_. To keep your settings from the beta, copy
   the WTF folder from _classic_beta_ to _forever_ with the game closed.)
   (Replace the old PetSkillScout folder completely.)
2. /reload or restart the game.
3. Open with /pss, /petskills or the draggable launcher icon.

SLASH COMMANDS
/pss              open / close the window
/pss settings     open the settings page
/pss rares        open Rare Pets
/pss pet          open My Pet
/pss route        open the skill Route
/pss next         arrow to the next stop of the route
/pss ammo         ammo count + arrow to the nearest place to buy ammo
/pss collection   open the Collection (looks, achievements, ranking)
/pss quests       open the hunter Quests tab
/pss net          open the Network tab (hunters online, live feed)
/pss passport     open your pet's passport card
/pss share        put your pet card into the chat input (you send it)
/pss queue        join / leave the taming queue of the rare near you
/pss scan         refresh character, zone and coordinates
/pss petdebug     print raw pet spellbook / action bar API data
/pss stabledebug  print stable API status and stable window widgets
/pss stableslots  inspect stable slot buttons (hover a slot first)
/pss raretest     preview the rare alert pop-up
/pss guardtest    preview the dungeon pet warning
/pss mapdebug     (world map open) show what the rare map layer sees
/pss arrow        stop the navigation arrow
/pss tooltip      switch the unit tooltip lines on/off

FEATURES
- Beasts: all 653 tameable beasts of WoW Forever in one list. Search by name,
  zone or family; quick filters Fast / Rare / Teaches a skill / For my pet;
  family, skill and rank dropdowns; sort by distance (nearest first), level,
  attack speed or name.
  Details: 3D model, level, attack speed, zone, spawn points, the skills it
  teaches (rank dots, pet level, new or known for your pet). Buttons: arrow,
  map, 3D view, Track (pins stay on the world map and minimap).
- My Pet: pet card (3D model, happiness, loyalty, training points, best food,
  Feed button), abilities and ranks read from the pet spellbook / action bar with
  rank dots, the next rank and "Where to learn", free skill slots (estimate),
  stable pets.
- Rare Pets: 82 tameable rares (incl. Season of Discovery and new Forever rares),
  wanted / tamed marks, radar that announces a rare when it appears on a
  nameplate, target or mouseover.
- Rare pets on the world map: one icon per rare on its zone (purple = rare,
  gold = wanted/selected, grey = tamed). Click: spawn area (all spawn points +
  outline). Shift-click: waypoint. Right-click: hide the area.
- Rare alert pop-up at the bottom of the screen with a 3D portrait, family,
  level and zone. Click: spawn area on the map. Right-click: close. Drag: move.
  /pss raretest shows a preview. Both features can be switched off in Settings.
- 3D model preview for creatures and stable pets.
- Unit tooltips (hunters): tameable + family + attack speed, whether your level
  allows taming, rare, the skills it teaches with the pet level, and whether
  your active pet already knows it / can learn it, plus your last sighting.
- Navigation arrow (TomTom style) to the closest spawn point, with distance;
  arrow buttons in Beasts, Rare Pets, the rare pop-up and
  Ctrl-click on rare map icons. It only shows the direction.
- Minimap icons for nearby untamed rares, tracked beasts and the arrow target.
- Rare sighting log: when and where you last saw each rare and how often
  (Rare Pets tab, map tooltips, unit tooltips).
- Pet care: happiness, diet and best food in your bags (My Pet tab), a warning
  when the pet stops being happy, and a Feed button (you click it; it casts
  Feed Pet on the chosen food). Shift-drag moves the button.
- Four themes: Journal, WoW, Classic, Moonglade (same layout, different colours/textures).
- Minimap button and shared rare sightings with your guild / group.
- Pet in dungeons: warning when you jump down with your pet following and when
  your pet fights far away from you, with buttons "Pet: stay" and "Pet: to me"
  (both also set passive). Key bindings: Esc > Key Bindings > AddOns >
  PetSkillScout. The game only allows pet commands from your own click or key
  press, so the addon never commands the pet by itself.
- Skill route (Route tab): pick skill ranks ("Bite 6", "Dash 2") or fill the
  route from your pet (best ranks its family can learn at your level). The
  addon picks a teaching beast for each one (tameable at your level, for your
  faction, with known spawn points), orders the stops by distance and guides
  you with the arrow. A stop is ticked off when your pet or Beast Training
  knows the rank; the arrow then moves on to the next stop.
- Ammo: arrows / bullets left on the My Pet card, a message when ammo runs low
  (and a big warning at a quarter of that), a check when you enter a dungeon,
  and the nearest place to buy: ammo vendors you visited (shared with your guild
  / group) or the nearest friendly town.
- Rare respawn timers: the time a rare was killed (or found dead / tamed) and
  how long it took to appear again; the Rares tab shows when it should be back
  and a "Respawn" sort. Kills are shared with your guild / group. Taming a rare
  marks it as tamed automatically.
- Hunter network: one click on "Connect" joins a hidden channel (PSSNet1), so rare
  sightings, kills, ammo vendors, taming queues and rankings are shared with
  all hunters with the addon on the realm (not only guild / group). Nothing is
  written to visible chat; it can be switched off in Settings > Hunter network.
  Wanted rares seen by anyone on the realm are announced to you.
- Pet cards in chat: "Share" puts "[PetSkillScout: Wolfie] Wolf 60, Bite 8..."
  into your chat input. Hunters with the addon can click it and see the card
  with the 3D model, skills and history; others read the text.
- Pet passport: a card for screenshots (model, where and when the pet was
  tamed, days together, skills, your collection and score) with a Screenshot
  button.
- Taming queue: hunters waiting at the same rare spawn see who came first and
  whose turn it is ("Your turn" when the rare appears). Joins automatically near
  the spawn of a rare marked as wanted.
- Collection tab: all 144 pet looks of WoW Forever (every tameable beast grouped
  by appearance) with 3D models, collected / missing / rare looks, arrow to the
  nearest beast with that look; 20 achievements with points; guild and realm
  rankings of hunters with PetSkillScout.
- Realm showcase: each look in the Collection shows how many hunters on the
  realm have it; the people button lists them (online first) and a click asks
  for the card of their pet with that look (active or stable pet).
- Training points planner (My Pet > Training points planner): plan ranks with
  a click on the dots, see points and the 4 slots, presets Solo / Dungeons /
  PvP / As now, and send the ranks you still have to learn to the Route.
- Quests tab: quest chains with strong rewards for hunters (bows, guns,
  crossbows, quivers and ammo pouches from level 7 to 60, incl. Rhok'delar
  and the new Forever rewards), for your faction. Status from the game:
  done (quest completed or the reward is in your bags / bank), in your
  quest log, available now, in N levels, or "yours is better". The gain of
  the reward for your spec is shown in attack power. Reminder in chat when
  a useful one becomes available at your level (and at login); the eye
  button hides a quest and its reminders.
- Quest ratings for every quest of WoW Forever: experience per minute
  against a typical quest at your level, plus gear upgrades from the
  rewards. Purple = worth it, normal, grey = not worth the time. Shown in
  NPC dialogs (the "!" turns purple / grey), under the quest window, in the
  quest log and in the Quests tab (modes "In this zone" and "Quest log").
- Quest markers on the world map: "!" at quest givers with quests you can
  take now (purple = worth it, yellow = normal, grey optional); click for
  an arrow to the quest giver.
- Optional auto-accept (Settings > Quests, off by default): only quests
  worth doing, or all. Hold Shift at the NPC to skip. This is the only
  feature that acts for you, and only when you switch it on.
- Settings page (gear icon): language, theme, window size, remember position,
  map / minimap icons and icon size, rare radar, pop-up, sound, chat message,
  tooltip lines, pet care reminder and Feed button mode.

DATA AND LIMITATIONS
- Quest database: AllTheThings commit 1528abd (2026-11-08). Pet teachers and
  beast positions from AllTheThings: commit d503738 (unchanged since).
- 653 tameable beasts, 548 of them with spawn points.
- Families use the client names (Scorpid, Tallstrider, Wind Serpent, Crocolisk);
  19 families incl. Fox and Core Hound, with shared and signature skills per family.
- Every rank of every pet skill has its required pet level and training points.
- New Forever family skills (Sonic Blast, Swipe, Web, Pinch, Dismember,
  Tendon Rip, Savage Rend, Dust Cloud, Mine!, Trickster's Dance, Lava Breath)
  have no known wild teaching beasts; the addon says so instead of showing an
  empty list.
- Teachers for Demoralizing Screech 1-4 and Lightning Breath 6 come from the
  AllTheThings Forever database. Lightning Breath 1 has no wild teacher there
  either, and that database lists only 3 ranks of Thunderstomp.
- Data comes from the Forever beta (build 1.60.1.704xx). Re-check after launch.
- 305 skill / rank records across 266 NPCs with 10,956 spawn points, imported
  from a community dataset (2026-10-06). Accuracy on the live realm is not
  independently verified. Coordinates that are unknown are never invented.
- Rank and pet level data: WCLBox Forever pet database and Forever guides.
- AllTheThings Forever database (MIT, PetDataATT.lua): 48 more teaching-beast
  records (mostly dungeon beasts) and positions of 196 tameable beasts on their
  own zone map, used where the addon had no spawn points (e.g. Zephras Isle).
  Checked on 2026-11-04: 162 beasts' spawn areas match an ATT position within
  3% of the map, 33 differ (ATT often has one point, e.g. a quest objective; to
  be checked in game), 103 beasts (mostly in dungeons and new Forever NPCs)
  have no known position yet.
- The rare radar sees only units the client shows (nameplates, target,
  mouseover). It cannot detect spawns out of view.
- "Distance" is a straight line, not a travel path. The skill route orders
  stops by straight-line distance between them.
- Respawn windows come only from what you and your guild observed; there is
  no built-in respawn data. A window is an upper bound: the rare may have
  appeared earlier than it was seen.
- Network data (sightings, queues, rankings, learned quests) comes from other
  players; learned quest givers count as confirmed only when two players agree.
  Other network data is not verified. Everyone in the queue must have PetSkillScout to appear in it.
- Pet looks: mmonster WoW Forever hunter pet data (Forever beta), 648 beasts in
  144 looks. A look is collected when a pet with it is your active pet, in your
  stable, or a rare you tamed.
- Town list for ammo: towns with a general goods vendor (positions from the
  mmonster Forever world map); exact ammo vendors are learned when you open
  their trade window.
- The addon does not automate taming, movement or any protected action.

SOURCES
https://wowforever.wclbox.com/en/lieren-chongwu
https://www.warcrafttavern.com/forever/guides/hunter-pet-families
https://www.warcrafttavern.com/forever/guides/hunter-pet-abilities/
https://github.com/Atraeau/WoW-Addons/blob/main/docs/api/README.md
https://mmonster.co/wow-forever/guides/hunter-pets/abilities  (ranks, levels, training points)
https://foreverchanges.pro/hunter-pets
https://foreverdb.net/pets
Model ID cross-checks: https://db.capycraft.org/
NPC and display IDs: AzerothCore world database (creature_template, creature_template_model)

CREDITS
Quest database (quest givers, positions, levels, previous quests,
objectives, rewards) and part of the pet data (PetDataATT.lua): AllTheThings by the ATT team
(https://github.com/ATTWoWAddon/AllTheThings), WoW Forever database, MIT
licence - the licence text is in QuestDB-LICENSE.txt.
Gear data and the quest / item IDs of the Quests tab: wow-classic-items
by Nakroma / nexus-devs (https://github.com/nexus-devs/wow-classic-items),
MIT licence - the licence text is in GearData-LICENSE.txt.

SUPPORT THE AUTHOR
If you enjoy PetSkillScout: https://ko-fi.com/darthrev1 or https://buymeacoffee.com/darthrev1

CHANGELOG
3.7.249
- Data update 2026-12-24: quests and gear (Hyjal Summit raid gear).

3.7.248
- Data update 2026-12-23: quests and gear.

3.7.247
- Data update 2026-12-22: Hyjal Summit raid quests, quest objective types, more Forever gear.

3.7.246
- Quest titles and giver names from other hunters only in your game language.
- Data update 2026-12-20: quests and gear.

3.7.245
- Winterspring Owl no longer listed as a Claw 7 teacher (it teaches Dive 3).
- Data update 2026-12-19: quests and gear (raid gear item levels).

3.7.244
- Ammo vendor names from other hunters only in your game language ("Ammo vendor" otherwise); your
  own visit uses your client's name.
- Data update 2026-12-18: quests and gear.

3.7.243
- /pss fps: frame rate and each addon's cost per frame over 30 s (the game's addon profiler).
- Data update 2026-12-15: raid gear of Hyjal Summit and Onyxia's Lair (shown with raids on), quests.

3.7.242
- Data update 2026-12-14: quests and gear (about 30 more Forever items confirmed).
- Gear sources: only real vendors (bosses and quest characters are no longer shown as vendors);
  a vendor that is always there comes before a Darkmoon Faire one.

3.7.241
- Gear compare: the off-hand weapon is valued at its real worth (auto attacks at half damage, more
  with Predator's Edge); a two-hander worn is compared with one-handers; off-hand weapons from
  level 20; the tooltip says "worth +N attack power". Survival is not pushed to dual wield while
  levelling.

3.7.240
- Slimmer nameplates (name and level inside a thin bar, small elite diamond and boss skull, cast bar
  under the bar); your debuffs above the nameplate also in combat, smaller, all of them.
- Fixed: invisible "tameable" tag on nameplates, hawk timer reading the game's time, grey item price
  in the bag strip, trainer on another continent, rare tooltip history line, gamepad frames moved
  again and again, action bar helpers without the game's compatibility functions.
- Data update 2026-12-13: quests and gear.

3.7.239
- Boss nameplates: fewer wrong boss marks - adds that come into view before their boss, elites not yet
  in the fight, raid adds while the raid boss is out of view, and the trash at the door after you
  died and ran back no longer get the boss look.

3.7.238
- Boss nameplates: a boss that runs in from afar is marked when its nameplate comes into view; when
  two elites of the same top level stand together, the one you target is the boss.
- Data update: quests (Hyjal Summit), pet teachers, vendors.

3.7.237
- Pet teachers: Forever's own teachers added (e.g. Vale Screamer for Lightning Breath 6, Mirrorscale
  for Lightning Breath 5, teachers of Dismember, Pinch, Sonic Blast, Tendon Rip, Dust Cloud, Mine!).
  The new Forever pet abilities are taught by beasts: the route and "where to learn" show them now.
  Beasts only in raids WoW: Forever does not have yet are marked and listed last, no route to them.
- No duplicate spells from the game: when the game puts a talent spell on a free button by itself and
  it is on your bars already, the extra copy comes off (own option, on by default; gamepad bars too).
- Boss nameplates: only the real boss gets the boss look - no more adds.
- Own bags: the key ring opens again.
- Data update: quests, vendors, raid bosses.

3.7.236
- Data update: quests (Darkmoon decks, Legacy of Valor, Head of the Obliterator), the bosses of the new
  raids Barrow Deeps and Hyjal Summit, two new quest rewards in the gear tab.

3.7.235
- Hunter network: if the game refuses the channel, the addon now says why; if a join gets no answer,
  it says so too. More members of the channel are found. If the network cannot work because sharing
  with guild and group is off, the connect button says so.
- Map buttons: the map is opened by the game itself (with its own map pin), so the game no longer
  blocks its own map pins in combat. In combat, or without an exact spot, you get a map link in chat.
- Vendors: the gear tab sends you to a vendor of your own faction (or one for both); items only the
  other faction sells are no longer offered as vendor items.
- Data update: quests.

3.7.234
- Pet attack macros in combat: no more chat spam. A blocked action is mentioned once, not on every press.
- Item and pet links go only into a chat box you opened yourself; if it is closed, the addon says to
  open it first (opening it from the addon could break your macros).
- Bug reports now include what the game blocked and the pet options, so such problems are easier to find.

3.7.233
- Data update: quests. Rhok'delar needs Molten Core, which WoW Forever does not have yet: the quest
  chain is marked not confirmed and the bow is not suggested in the gear tab.

3.7.232
- Combat: the window opens and closes in combat without "blocked" errors (gamepad mode: the map
  button no longer locks the window); if it ever cannot, it says so once and does it after the fight.
- Gamepad: the window gives the gamepad buttons back when a fight starts.

3.7.231
- Data update: quest and vendor positions in Eastern Plaguelands match the WoW Forever map; quests.

3.7.230
- Hunter network: "found a quest" only for quests you really found; quest titles in your language and
  no longer renamed by others; "My events" shows only yours; answers go only to who asked and live
  rare news goes first; rare spots count as confirmed only when two hunters saw them; names no longer
  cut in the middle of a letter (saved data repaired); smaller saved data; system chat lines are no
  longer hidden; the online list counts hunters who answered.

3.7.229
- Theme: smoother - a target change, quest updates and aura changes no longer restyle everything;
  loading screens keep the theme on; windows the game loads later are themed at once.
- Nameplates: the cast bar and the interrupt warning work again; aura timers and stacks stay visible.
- Bags in the game's language; the player cast bar in the theme.
- Data update: quests and vendor items.

3.7.228
- Gear tab: best-in-slot lists of the three hunter specs lead every slot (Survival: two one-handers);
  the spec follows your talents; Survival values melee first; WoW Forever's own items (new dungeon
  drops, crafts, vendors); every item says where it comes from, quest rewards with the quest giver
  and the quests before it; no staves; mail from level 40; numbered list, the worn item in its place.
- Action bars: option to take off spells you no longer know after changing talents (off by default).
- Data update: quests (Field of Honor, Undermine), vendor items.

3.7.227
- Data update: new quests (Field of Honor weeks 4-10, Junkboxes Needed 2/2), quest class fix.

3.7.226
- Data update: new quests (Additional Runecloth), quest prerequisites and giver positions,
  Cenarion Circle vendor items.

3.7.225
- Gear tab: the character model shows your own look (with your transmog) and opens without a freeze;
  the upgrade list is worked out over a few frames.
- Moonglade theme: the tabs no longer overlap the title.
- Gear: items from content not yet in WoW Forever are left out; rare NPCs no longer show as vendors.
- Data update: quests and beasts.

3.7.224
- Gear: an armory view (your character with every slot, the best items for each slot at your level,
  try them on the model, whole sets; a slot dropdown). Only WoW Forever items, no other classes' set
  pieces, raid items hidden while raids are closed, items the server does not have are left out.
- Window themes: each theme has its own look; new Hunter's Camp theme; WoW theme = a painted tavern
  with a living hearth and candles; Moonglade = night elves of Warcraft III (painted grove with
  flowing waterfalls, a frame of twisted branches, Warcraft III buttons and title, readable texts);
  Journal = a forest at dusk. A header button turns the theme animations on (off by default).
- Fixed: header chips over the tabs; the world map opening under the window; map buttons in gamepad
  mode; addon buttons jumping onto the minimap after login. Rhok'delar chain also needs Onyxia.
- Data update 2026-12-01: AllTheThings commit a6c340c; hidden tracking entries are no longer quests.

3.7.223
- Gear: attack power is counted only when the item itself shows it. Strength (no use for a hunter's
  shots) and a wrong entry in the item data could make an item look like an upgrade (Warbear Woolies
  over Shadowcraft Pants).

3.7.222
- Data update 2026-12-01: AllTheThings commit 1fcd961 (new quests and rewards, more quest givers and
  objectives); quest names no longer show internal notes from the data source.

3.7.221
- Data update 2026-11-30: AllTheThings commit 0575bb7 (quest givers and positions, prerequisites,
  objectives); learned data from the game (new quests and rare beast spots).

3.7.220
- Action bar helper: picks spells by their ID and checks what it holds (no more another spell in place
  of yours), leaves buttons alone right after a spec switch, sees Forever's bars 5-7, and takes off
  the extra copy of a talent spell the game puts on a free button on a spec switch.
- Own bars for each spec: also bars 5-7; spells the game puts on the bars a moment later are handled.

3.7.219
- Own bars for each spec: spells the game puts on free buttons right after a spec switch no longer
  end up on the spec's bars (no more duplicates growing with every switch).

3.7.218
- Own action bars for each spec (Settings > Interface, off by default): after a spec switch the bars
  you set up for that spec come back; the first switch copies your current bars. Never in combat.
- Data update 2026-11-30: AllTheThings commit 1beb0b9; learned data from the game.

3.7.217
- Ta'shkal: every known Corrupted Cat Figurine spot and the Lonely Lantern on the Mount Hyjal map
  and minimap (step 1 / step 2 with tips); optional golden aura on the figurine (off by default).
- Optional aura on the usable object in front of you (off by default).
- Pet food: the full WoW: Forever food list (378 items, new Forever dishes and meats included); the
  Feed button also finds food in the reagent bag and, with nothing to eat, says so.
- Theme: swing timers in the theme style.
- Data update 2026-11-29: AllTheThings commit 2b41254 (Forever tier 0.5 quests and rewards).

3.7.216
- Theme minimap: the game's addon menu button joins the addon button bar; coordinates inside the map
  bottom left and a small day/night badge bottom right, both following the map size.
- Quests: Rhok'delar and other items made from quest rewards; quests for both factions imported;
  raid quest rewards follow the Raids switch. Bosses: trash mobs no longer counted.

3.7.215
- Newer version notice: players with the addon tell each other their version (guild, group); one
  chat line when a newer one is out, reminded at the next login.
- Bosses: trash mobs no longer counted as bosses; a rare elite can be the encounter boss.
- Data update 2026-11-29: AllTheThings commit 83a6cc9; learned data from the game.

3.7.214
- Quests: quests written for both factions in AllTheThings are imported (+242 entries, e.g.
  Corruption of Earth and Seed in Maraudon); items made from a quest reward count as rewards
  (Rhok'delar); raid quest rewards follow the Raids switch in the Gear tab.
- Data update 2026-11-28: AllTheThings commit c5eb800; learned data from the game.

3.7.213
- Data update 2026-11-28: AllTheThings commit 14e61d4; learned data from the game.

3.7.212
- Theme: quest titles written in black inside gossip and quest windows are light now.
- Data update 2026-11-27: AllTheThings commit 789b0fe; learned data from the game.

3.7.211
- Hawk timer: moved with /pss move like the other frames (plain drag while unlocked); Shift-drag
  still works any time.

3.7.210
- Settings: new section Sizes and positions (chat width/height, minimap size, size of each part,
  reset buttons).
- Theme: 24 more game windows themed; classic art inside windows (item slots, money boxes, old input
  boxes, parchment) replaced; dark text lightened in the spellbook, bank, mail, profession book and
  black market; the flight map is no longer hidden.
- Data update 2026-11-27: AllTheThings commit dcdee66; learned data from the game.

3.7.209
- Rare alert window and sound are on by default for new players (saved choices kept).
- Data update 2026-11-26: AllTheThings commit 0b14eb6 (Ghostfang Alpha in Mount Hyjal teaches
  Bite 8 and Furious Howl 4); learned data from the game.

3.7.208
- Nameplates (theme): raid target icons (skull, shield...) sit left of the level box, above the bar.

3.7.207
- Nameplates: with "Stack nameplates" off the game's own stacking setting is never touched (it was
  turned off after every load and fight).

3.7.206
- Report a problem button (bug icon) in the window header: report page link and a diagnostic code.
- Learned pet skills and ranks are read from the Beast Training window.
- Gear: the where-to-get button opens the map with the game's own pin at the quest giver or vendor.
- Fixed a Lua error when talking to a trainer.
- Data update 2026-11-25: AllTheThings commit 0c78f3f; learned data from the game.

3.7.205
- Data update 2026-11-23: AllTheThings commit e9d81ff (class quests in the capitals, Emerald Circle,
  Goblin Lockpicks, Kum'isha reworked for Forever); learned data from the game (27 quests, 2 vendors,
  20 rare spots).

3.7.204
- Data update 2026-11-22: AllTheThings commit 5957922 (paladin Whisper chain, River Ends, Rapid
  Escape; Betrayed 3/4 and 4/4 removed in Forever); learned data from the game.

3.7.203
- Gear: Careful Aim counted from your talent rank (/pss aim shows it); haste and resistances counted;
  changes under 0.5 % count as no change; an item you already wear is marked as equipped;
  Intellect and Spirit valued for the mana they give.
- Theme: quest icon on nameplates of mobs your quests need; bags keep their place.
- Data update 2026-11-21: AllTheThings commit 61be486; learned data from the game.

3.7.202
- Data update 2026-11-21: AllTheThings commit f58fc19 (Soulforge / Five Thunders quests, Shen'dralas
  quests, mount choices of the riding quests; vendor goods given as rewards read again).
- Theme: bosses in Forever dungeons get the boss nameplate during the encounter.

3.7.201
- Gear: a ring or trinket is compared with each of the two equipped ones; stat differences drop
  the fraction like the game's own comparison.
- Theme: a mob tagged by someone outside your group turns grey on its nameplate at once.
- Data update 2026-11-20 (2): quest giver positions from AllTheThings commit 792e1a4; learned data
  from the game (7 quests, 6 rare spots).

3.7.200
- Data update 2026-11-20: quests, rewards, beasts and bosses from AllTheThings commit 6276795;
  learned data from the game (8 quests, 1 vendor, 14 rare spots).
- Quests: a reward whose stats the server has not sent yet no longer marks the quest as outgrown.
- Theme: boss nameplates, addon buttons attached to the minimap (option to detach), item
  targeting in bags (supply crates, enchants), light text in quest windows.

3.7.114
- Theme: game menu and other newer buttons lose the red button art and the red glow on hover.

3.7.138
- Data update 2026-11-16: AllTheThings 9d6c28a (5067 quests: +3 new - A Lesson in Literacy, Legashi Horns,
  The Old Key; quest givers for 4540). New pet teacher: Gray Fox (Duskwood, 22-23) teaches Trickster's Dance 1.
  Learned data +1 quest.

3.7.137
- Data update 2026-11-15 (2): learned data +8 quests +22 ammo vendors +13 rare spots (AllTheThings unchanged).
- Cooldown Manager: groups stacked and centred over the bars as one block with the hawk squares; held in place
  while the game re-lays them out (no jumping on casts, also after loading screens).
- Hawk squares always shown once Summon Hawk is known (same look in and out of combat).
- Quest tracker marks: gold "?" ready to turn in, dot in progress, a slim accent bar for the quest you follow.
- No tracker update from addon code any more (it made the game block its right-side frames in combat).
- CPU: hawk timer and Cooldown Manager styling run less often.

3.7.124
- Summon Hawk timer: two squares in the look of the Cooldown Manager icons (spell icon, seconds left, a
  shade running down with the hawk), next to the Cooldown Manager; the edge glows when to recast.
  Reads the hawks from the game (summon slots / buffs) when it can, else counts 18 s ("~").
- Cooldown Manager in the theme: icon inside a thin edge, theme font for timers and charges, flat buff bars.
- /pss hawk and /pss cdm diagnostics.

3.7.119
- Summon Hawk timer: bars with the time left for each hawk (18 s, up to two), and a glow on the bars
  and the Summon Hawk button when it is time to recast. Shift-drag to move. Option in Hunter settings.
- Theme: the game's Cooldown Manager icons in the theme, placed right above the action bars
  (option; off: Edit Mode places them).

3.7.118
- Theme: game menu buttons and other three-piece red buttons fully themed (centre piece too).
- The "PetSkillScout" button under the game menu is gone: the addon is on the gamepad Main Menu wheel.
- /pss book, /pss menu and a longer /pss under for theme diagnostics.

3.7.113
- Theme: the flight map keeps its own look (its map picture was hidden).

3.7.112
- Theme: the book / letter window is themed (it was skipped when another window failed to theme).

3.7.107
- Theme: books, letters and plaques (item text window) without the parchment, light text like quest pages.

3.7.106
- Data update 2026-11-15: AllTheThings 95bb427 (5064 quests: +305 - Mount Hyjal, Felwood, Winterspring,
  Azshara and many Forever zones; quest givers for 4473), learned data +5 quests +2 vendors +2 rare spots.
  Pet data and gear source unchanged.

3.7.105
- Data update 2026-11-14 (2): AllTheThings 53e56b7 (4760 quests: +1 new, 14 updated), learned data +1 ammo vendor
  +6 rare spots. Pet data and gear source unchanged.

3.7.104
- Beasts tab: "Not known yet" filter - hides beasts that only teach skill ranks you already know (ranks
  learned at Beast Training plus your active pet's).

3.7.103
- Prairie Wolf Alpha (Mulgore) no longer listed for Furious Howl 1: players report it does not teach it in
  Forever. Furious Howl 1: Worg (Silverpine), Coyote Packleader (Westfall), Mist Howler (Ashenvale).

3.7.102
- Data update 2026-11-14: AllTheThings d8dedab (4759 quests: +2 new - Uncanny Crystal, Unstable Magic; 7 updated),
  learned data +2 quests +2 rare spots. Pet data and gear source unchanged.

3.7.101
- Pet guard: no jump / fall alert any more; one alert when your pet is very far from you in a dungeon
  (over 70 yards for a few seconds, fighting or not, not on Stay).

3.7.100
- Pet guard alerts in dungeons (jump down, pet fighting far away, aggressive pet) are off by default;
  turn them on in the options.

3.7.99
- Data update 2026-11-13 (2): AllTheThings 5692632 (4757 quests: +30 new - Mount Hyjal / Ashenvale / Felwood
  quests: Beneath Nordrassil, Reclaiming Ravencrest, Preserving Eldarath, Slay the Spitelash, Forlorn Gardens,
  Agamaggan's Blood...; 70 updated), learned data +13 quests +8 rare spots. Pet data and gear source unchanged.

3.7.98
- Addon button bar: one column; buttons get smaller to fit instead of starting a half-empty column.

3.7.97
- Addon button bar: every icon fills its square the same way (some were smaller).

3.7.96
- Author line in the window, the settings and the button tooltips; one chat line per new version.

3.7.95
- Data update 2026-11-13: AllTheThings 1c4d146 (4727 quests: +24 new - State Secrets, Our Man in Theramore,
  The Secret Prison, The Man in the Iron Chains, Finding Tan'jani, A Bit of Wet Work, Weed Whacked...; 58 updated),
  learned data +14 quests +26 ammo vendors +8 rare spots. Vulgara the Insatiable is a Bat (hotfix of
  2026-11-10 moved it to its correct family). Pet data and gear source otherwise unchanged.

3.7.94
- Rare pets list: named Forever elites you can tame - Vulgara the Insatiable (Zephras Isle), Ukorsbane
  (Durotar), Elmpaw (Elwynn Forest), Ghostmaw (Riverglades).

3.7.93
- Gamepad UI: the addon no longer opens the world map or closes the game menu itself (the game blocked
  SetPreferredGamepadInteractTarget); pin and arrow are set, open the map yourself.

3.7.92
- Data update 2026-11-12: AllTheThings 21a4229 (4703 quests: +30 new - riding quests "Your First ..." and
  "Learning to Ride" for every race, Dunemaul Dues, Gritty Business, Gnomish Garbage, Oasis, The Dragon's Journal...;
  56 quests updated), learned data +3 quests. Pet data and gear source unchanged.

3.7.91
- Data update 2026-11-11 (2): AllTheThings 57b62d2 (4673 quests: +17 new - Shen'dralas pylons chain,
  Mana Mania, A Taste of Home, The Orphan, Sisters In Duty...), learned data +3 quests +3 vendors +7 rare spots.
  Pet data and gear source unchanged.

3.7.90
- /pss cpu login: measures the first 30 s after login (load time, work, longest pass).

3.7.89
- Quests tab: the row text and the map button show the first NPC of a chain still to do.

3.7.88
- Quests tab: the arrow goes to the start of the chain; quest names without later-expansion variants.

3.7.87
- Quests tab: a quest that needs earlier quests shows how many are done instead of "available now".

3.7.86
- Quest givers' names without later-expansion variants ("Hemet Nesingwary Jr. [TBC+]").

3.7.83 - 3.7.85
- Greater Friend of the Library: library books turned in (x / 25) and a note.

3.7.82
- Gear compare: hit and crit chance are read in percent from the item tooltip (+0.3% hit was
  counted as +3% and made such items look much better than they are).

3.7.81
- Data update 2026-11-11: AllTheThings c973dee (4656 quests: +23 new - Krol'dok quests, Eye of Mugg,
  Gettin' Buzzed, Treaty Obligations, Fledgling Rescue, WANTED: Ohk'zi...; 153 quests got giver NPC/position),
  learned data +5 quests +2 vendors +5 rare spots. Pet data and gear source unchanged.

3.7.80
- The broken-gear figure sits between the chat and the action bars.

3.7.79
- Quest tracker: a full update shortly after a quest is turned in or abandoned (empty gaps).

3.7.78
- Main bar page arrows hidden by the theme can no longer be clicked by accident.

3.7.77
- /pss tracker: quest tracker diagnostics.

3.7.76
- CPU: the quest tracker no longer relays itself out without end (3.7.74), and the Gear tab
  redraws only while the window is open (item data asked for by 3.7.75 kept it busy).

3.7.75
- Gear tab: the skill a crafted item needs is read from the game (pattern tooltips and the
  trainer window), so Forever values replace the Classic ones (e.g. Barbaric Bracers 140).

3.7.74
- Quest tracker theme: no more empty gaps between quests after turning one in (the tracker
  now measures lines with the theme font).

3.7.73
- Data update 2026-11-10: AllTheThings 007a007 (4633 quests: +8 new - Saltseer quests, Lost Shipping Crates,
  The Web of Magic, Vengeance of the Highborne...), learned data +1 quest +2 vendors +4 rare spots.
  Pet data and gear source unchanged.

3.7.72
- Data update 2026-11-09 (2): AllTheThings 9fe40f7 (4625 quests: +2 new - Tome of Twilight, Learning to Ride;
  7 Riverglades quests got giver NPC/position; Darkmoon Faire ticket turn-ins removed by ATT).
  Pet data and gear source unchanged.

3.7.71
- Route: "learned X of Y" is said once per goal; ranks your pet knows are remembered.

3.7.70
- World map: quest, beast and rare pins are laid out the moment the map opens or changes
  (they stood at the previous map's places for a moment and then jumped).

3.7.69
- Rare beasts tab: attack speed of each rare, read in the game when you hover or target it.

3.7.68
- Route tab: "Hunter trainer" and "Pet trainer" buttons open the map with an arrow to the
  nearest one. Hunter trainers come from AllTheThings; every trainer you talk to is remembered
  (the only source for pet trainers so far).
- Action bars 4 and 5 as 4x3 squares beside the main bars; all bar buttons on one layer
  (one cell of bar 3 could not take spells). /pss bars and /pss under for diagnostics.

3.7.64
- Quest marks of the addon (map, minimap, objectives) are off by default now: turn on
  "Quest pins" in the options. Quest ratings in NPC dialogue stay on.

3.7.63
- Data update 2026-11-09: AllTheThings 9bcc9ac (4633 quests: +3 new, 18 quests got giver NPC/position,
  4 got objective marks), learned data +1 quest +2 rare spots. Pet data and gear source unchanged.

3.7.62
- Fixed: the "pet fighting far away" check in dungeons used a range check the game blocks in
  combat (thousands of blocked-action messages). In combat only the party range check is used.
- Data update 2026-11-08: AllTheThings 35d1d56 (+174 quests), learned data +1 quest.
- Minimap: pins redraw at once indoors/outdoors; addon button bar is flat, square and packed.
- Gear tab redraws right after you equip an item; quest pages lose the parchment under the theme.

3.7.56
- Data update 2026-11-08: AllTheThings d6c8eb5 (one hidden quest trigger), pet teachers, gear and
  learned data unchanged.

3.7.55
- Minimap pins use less CPU while you move (full pass once a second, quick shift between).
- /pss cpu keeps its result for the developer.

3.7.54
- Data update 2026-11-08: learned data from players (+2 rare spots). AllTheThings (1528abd),
  pet teachers and gear data unchanged.

3.7.53
- Hunter network sends nothing from inside dungeons and raids (messages can be blocked there);
  receiving is unchanged and records go out again after you leave.

3.7.52
- Data update 2026-11-08: learned data from players (+1 quest, +1 rare spot).
- Diagnostics: blocked actions are logged per call path with counts and times.

3.7.51
- Hunter network feed: records your addon only passes on to others are no longer listed as your
  finds; your own line appears only for a quest you found that our data lacks.

3.7.50
- Data update 2026-11-08: learned data from players (+13 quests, +9 ammo vendors, +9 rare spots).
  AllTheThings (1528abd), pet teachers and gear data unchanged.

3.7.49
- Rare alert sound follows the beast family: wolves howl, cats roar, bears, boars, spiders, birds
  and the others use their own creature voice from the game files. /pss raresound plays them all
  (or /pss raresound cat for one).

3.7.48
- Hunter network feed shows only news: rares (seen, tamed, killed, queues) and quests or ammo
  vendors our data does not have yet - each once. Hellos and already known quests/vendors are
  no longer listed (they are still received and counted).
- Gamepad: the hint strip sits under the window instead of over its footer.

3.7.47
- Data update 2026-11-08: quest database from AllTheThings commit 1528abd (1 quest gets its giver:
  Locating the Lost City, Horde, Badlands); pet teachers unchanged (48 beasts, 196 positions);
  gear data unchanged; no new learned data.

3.6.4
- Gamepad: the keyboard-and-mouse backing behind the bags no longer pops up again when the
  theme re-skins the bags and micro menu (it stays hidden in gamepad mode and when the bars
  are hidden).

3.6.3
- Gamepad: records the frames of the radial "Main Menu" (Start button) when it is open, to add
  a PetSkillScout entry there later. The button is under the classic game menu ("Game Menu"
  in the wheel).

3.6.2
- Gamepad: the window opens from the "PetSkillScout" button under the game menu; the L3 + R3
  combo is removed.

3.6.1
- Gamepad: two ways to open the window without key bindings - a "PetSkillScout" button under
  the game menu (Start / Menu button, pick it with the gamepad cursor), and holding both
  sticks (L3 + R3) for half a second (the addon only reads the button state). /pss gamepad
  shows whether both are available.

3.6.0
- Gamepad control of the window (GamepadNav.lua, only in gamepad mode while the window is
  open): LB / RB switch tabs, the d-pad moves a gold selection frame to the nearest button,
  A presses it (its tooltip shows), B closes the window, X goes back, Y opens settings. A hint
  strip at the bottom of the window shows the buttons. New key binding "Open PetSkillScout"
  (Key Bindings > AddOns) can be put on a gamepad button.

3.5.2
- Gamepad bar: every button shows a small glyph in its corner - d-pad arrows and the face
  buttons X / Y / B / A in their colours (the game drew them into the hidden round backings).

3.5.1
- Gamepad bar: the button glyphs (A, B, X, Y, LT, RT...) are back - only the big round art of
  the backings is hidden.

3.5.0
- Gamepad action bar in the theme (GamepadTheme.lua, only in gamepad mode): all gamepad buttons
  get the theme's action button look (square border, cropped icon, theme fonts and colours of
  the chosen theme), the big round backings behind the button groups are hidden, and the
  whole gamepad bar is scaled to 85 % (out of combat; button positions stay with the game).

3.4.5
- /pss gamepad: the frame dump is fail-safe (every step protected, partial result and the error
  are saved) and prints how many frames were saved.

3.4.4
- /pss gamepad also saves a dump of the gamepad interface frames (names, sizes, positions) to
  the saved variables - groundwork for the themed, compact gamepad button layout.

3.4.3
- Gamepad layout: player / target frames a little further out (clear of the centre buttons);
  the bag and micro menu backings are always hidden in gamepad mode.

3.4.2
- Gamepad layout matched to the game's own gamepad interface: player frame left above the left
  button cluster, target mirrored on the right, cast bar above the centre buttons.

3.4.1
- Gamepad, step 2 (separate file GamepadTheme.lua, only while a gamepad is in use): the theme's
  player and target frames move up above the gamepad button clusters (unless you placed them
  yourself), the cast bar too; everything goes back with keyboard and mouse. The backing
  strips of the micro menu and bags hide when the game hides those bars.

3.4.0
- Gamepad, step 1: new separate module (Gamepad.lua) that only detects the gamepad (enabled in
  the client, last input) and reports changes to theme code - the themes themselves are not
  changed yet. /pss gamepad prints what the client reports and the gamepad interface frames
  on screen, to design the gamepad layouts on real data.

3.3.16
- Quest pins: a pin hidden with right click ("giver is not here") comes back by itself when
  that NPC offers you a quest.

3.3.15
- Quest pins: pins of nearby givers are spread only when they would really cover each other
  (0.2 % instead of 0.6 %, smaller ring), so they stay on their NPC. Grey "not worth it" pins
  are as big as purple ones, with a light edge and a light "!" on black - easier to see.

3.3.14
- Skills: the character's skill list is always read, not only when GetProfessions returns
  nothing - Fishing, Cooking and First Aid (with their ranks) are often only there, so
  skill quests and their minimum levels work again. /pss skills shows every source.

3.3.13
- Quest pins: skill quests (e.g. Gaffer Jacks - Fishing) were hidden although you have the
  skill: on WoW Forever secondary skills can be missing from the skill lists. The profession
  spells in your spell book (Fishing, Cooking, First Aid, Skinning, crafts) count now.

3.3.12
- Quest pins checked at the NPC also when the NPC has a single quest for you (the game opens
  that quest directly, without a list): its other database quests lose their pin, so the pin
  colour follows only the quests the NPC really offers.

3.3.11
- Quest pins checked at the NPC: when you talk to a quest giver, its database quests that the
  NPC does not offer (skill level too low, hidden condition) lose their pin until your level
  or a skill changes; offered ones always keep it. The database only says which skill a quest
  needs, not the level - known single cases are listed (Easy Strider Living: Cooking 10).

3.3.10
- Quest pins: quests that need a skill (e.g. Easy Strider Living - Cooking) showed even without
  the skill when the client has no GetProfessions. The character's skill list is read now
  (matched by the localised name of each skill's base spell); crafted gear uses it too.
  /pss skills lists the skills the addon sees.

3.3.9
- Completed quests are tracked by the addon too: the server's full list is read at every login
  (so it survives reinstalls), every hand-in is recorded, and a done quest marks the quests
  its chain required as done. Map pins and the Quests tab ("Done") use the same list.
  /pss questdone reloads it and shows how many completed quests are known.

3.3.8
- Quest pins: every quest an NPC actually offers you (gossip, greeting or quest window) is
  remembered as available - its pin shows even when the database conditions (level,
  previous quests, skill) disagree, and quests the database lacks get a pin at the NPC.
- /pss questwhy lists the database quests near you and why each one has no pin (level N,
  needs <quest>, skill, rep, side, race, class, holiday, no giver, hidden by you) - for
  reporting mismatches with the game's "!".

3.3.7
- Quest pins sit right on the giver again (no offset), under the game's own quest icons on the
  world map, so a turn-in "?" is always on top.

3.3.6
- Quest pins: quests started from an object (wanted posters, books, plaques - 293 in the
  database) get pins again; the database now stores the start object. Before, every quest
  without an NPC giver was left off the map.

3.3.5
- Quest pins smaller: world map 12-14 px (was 18-22), minimap 9-10 px (was 13-16), smaller
  offset and spread ring, so the game's own quest icons stay visible.

3.3.4
- Quest pins, all zones: one pin per quest giver. Different NPCs are never merged any more
  (245 giver spots in the database were still swallowed at 0.3 %); pins that would overlap
  are spread in a small ring around the spot, on the world map and the minimap.

3.3.3
- Quest pins: many available quests were missing. Quests needing a profession or secondary
  skill (Cooking, Fishing, First Aid...) are shown when you have that skill, and reputation
  quests when your standing is enough (the database now stores the faction and value) -
  before, all of them were hidden. Givers are merged into one pin only when they stand on
  practically the same spot (0.3 % instead of 1 %: in towns, different NPCs were merged).
- Data update 2026-11-06: quest database regenerated from AllTheThings b50b6d8 with
  reputation requirements; learned data from play (+1 quest, +4 ammo vendors, +2 rare spots).

3.3.2
- Quest pins: when the game reports the quests you can take on a map (C_QuestLine, the "!" of
  the game's map), that list is used - with the game's own giver positions - and rated as before.
  Quests the game offers but the database lacks get a pin too (and are saved for the next data
  update); database quests the game does not offer get none. /pss questsrc shows which source
  is used on your map.

3.3.1
- Minimap: quest objective marks too (same as the world map), next to the merged quest giver
  pins and exact placement from 3.3.0.

3.3.0
- Minimap: pins are placed from the game's world coordinates (exact for every zone, any zoom
  or rotation) and the client's own minimap view radius, not from estimated zone sizes.
- Quest pins: givers standing almost on the same spot share one pin (names listed in the
  tooltip).
- Quest objectives: a small mark at the first objective of each unfinished quest in your log
  (from the quest database; Settings > Quests, on by default), under the game's own icons.

3.2.4
- Quest pins: drawn under the game's own quest icons on the world map, so turn-in "?" and the
  game's "!" are never covered.

3.2.3
- Theme: the bag row (and micro menu) jumped to the middle of the screen on level up - the game
  moved it back to its own spot. When the game moves them now, they are put back above the
  info bar (right after combat if it happens in a fight).

3.2.2
- Quest learning: a quest opened at an NPC more than 3 % of the map away from the database
  position (or on another map) is recorded and shared too, with the last three quests you
  handed in (a hint for quests that appear only after a condition). Once two players (or you)
  confirm the spot, the map pin moves there; a pin hidden with right click comes back at the
  new spot.

3.2.1
- Quest pins: right-click a quest pin (world map or minimap) to hide it when the giver is not
  there (wrong position in the database, or the NPC appears only in some phase). /pss pinsreset
  shows hidden pins again.

3.2.0
- Gear: crafted items of your professions (Leatherworking, Blacksmithing, Tailoring,
  Engineering, Alchemy, Enchanting) are recommended like quest and dungeon gear when they are
  better. Items you can already wear are shown even if your skill is still too low ("your skill
  20" in red, "you can make it" in green); the tooltip lists the skill needed and reagents.
  Data: 244 Classic crafted hunter items from wow-classic-items (MIT), tools/gear/gencraft.py.
  Recipes added only in WoW Forever are not in this data.

3.1.13
- Quest pins: holiday quests are shown again while their holiday is on, read from the game
  calendar (Lunar Festival, Hallow's End, Darkmoon Faire...). The quest database stores the
  event ID of each holiday quest. /pss holidays lists today's holidays. If the client's
  calendar has no holidays, holiday quests stay hidden.

3.1.12
- Quest pins: holiday quests (Lunar Festival elders, Hallow's End, Darkmoon Faire and other
  events - 219 quests) no longer get map pins; their givers stand there only during the event.
- Data update 2026-11-06: quest database from AllTheThings commit b50b6d8 (1 new entry,
  24 small changes, e.g. Arugal's Folly is now a 5-part chain).

3.1.11
- Network: players of other (connected) realms cannot be whispered on WoW Forever, so only
  same-realm channel members are whispered. The "not found" filter now uses the moment the
  whisper actually left the queue (it could be 30+ s later), with a 60 s window.

3.1.10
- Quest pins: drawn a little up and right of the giver (beside the game's own "!") on a round
  backing in the rating colour - purple worth it, gold normal, dark with a grey edge not worth
  it - on the world map and the minimap.

3.1.9
- Auto Shot bar: the real time between shots is measured (shortest of the last three) and used
  when the game's speed value is hidden or stale, e.g. after switching to a faster gun. The
  measurement restarts on a weapon change or speed buff.

3.1.8
- Theme: "blocked: MicroMenuContainer:SetPointBase()" on level up. The micro menu and bag row
  are no longer anchored to the addon's info bar; they get a screen position instead, so the
  game can re-lay them out in combat.

3.1.7
- Network: "player not found" lines are hidden whatever the client's wording (any system line
  naming someone the network whispered in the last 15 s). Channel members who never answered
  get only one hello per 30 minutes; other messages go only to hunters who have answered.

3.1.6
- Network: whisper names include the realm when the player is on another connected realm (from
  the player GUID). Members are also read from the client's channel roster.

3.1.5
- Network: /pss netlist shows the network members (whisper targets) and who was not found.

3.1.4
- Hunter network: "No player named X is currently playing" lines for network whispers are
  hidden from chat, and such players are left out of the network for 30 minutes.

3.1.3
- Hunter network: channel text from addons is only allowed during a key press on WoW: Forever,
  so automatic messages were blocked (ADDON_ACTION_BLOCKED). The network now sends addon
  whispers to each member of the network channel (members from the hidden channel list, join
  notices and incoming messages; up to 40, paced). Hello every 10 minutes.

3.1.2
- Quests / Gear: "Open the zone map of the quest giver" now also marks the giver on the map
  for 8 seconds (pulsing gold ring with the name).

3.1.1
- Gear: empty slots get a recommendation. If nothing practical exists at your level, rare drops
  are offered too; if the database has nothing for the slot yet at your level (rings start at
  14, shoulders 18, head and neck 25, trinkets 46), the nearest later item is shown greyed
  with "from level N" and where to get it.

3.1.0
- Hunter network works on WoW: Forever. The server accepts addon messages in chat channels
  but never delivers them (/pss netdiag), so the realm network now sends short hidden text
  lines "PSS~..." in its channel (hidden from all chat windows, at most one line per 3 s
  after a burst of 3). Guild, party and whisper still use addon messages. Hunters on older
  versions cannot be heard until they update.

3.0.13
- Network: /pss netdiag also tests a whisper by full name, the logged addon message and plain
  hidden text in the channel.

3.0.12
- Network: /pss netdiag tests whether addon messages reach the realm channel (send result and
  echo per channel type); incoming messages are counted by type in the saved file.

3.0.11
- Quests: optional auto turn-in (Settings > Quests, off by default). Finished quests are handed
  in at the NPC; when there is a choice of rewards the window stays open for you. Shift skips.

3.0.10
- Network: hunters seen joining the channel who have not sent their data yet show
  "no data yet (older version?)" instead of "?".

3.0.9
- Theme: the Hunter Network tab on the right was cut off by the tab strip (invisible); the
  right-side tabs are now drawn on the dock itself.

3.0.8
- Theme: the chat text size is right after login - the size the game puts back a moment
  later is re-scaled at once (no need to pick the size again in the menu).

3.0.7
- Theme: a loose Hunter Network chat window (tab floating over the chat) is docked back at
  login and placed on the right next to Combat Log. /pss chatdebug lists the chat windows.

3.0.6
- Theme: the Hunter Network tab could float over the chat; the right-side tabs are now anchored
  to the tab strip itself.

3.0.5
- Theme: the Combat Log tab sits on the right edge of the chat tab strip with the Hunter Network tab next to it (both kept last in the dock).

3.0.4
- Minimap: the spawn area of the rare selected on the world map (purple dots and outline)
  is drawn on the minimap too, clipped to its edge.
- Rare alert: no alert for a rare beast that is already someone's pet - only for free ones
  in the world.
- Theme: dragging or swapping chat tabs no longer breaks the chat. A tab dragged out of the
  dock is docked back after the drop, and the main chat is not pulled back while dragging.

3.0.3
- Feed button: Feed Pet is now cast straight on the food (no "/use" line), so the hunter no
  longer eats the food himself.
- Taming level: the tooltip uses the real level of the beast under the mouse; a beast one
  level above you is shown as too high. Atlas records with a level range above yours say
  "Some levels can be tamed".
- Quest pins: only quests given by an NPC get a pin (item/object-started quests and ATT
  entries for later expansions were shown on empty spots). Grey "not worth it" now also
  covers quests with poor experience per minute, not only low-level ones.
- Hunter network: hunters who join the network channel count as online at once (and get a
  hello back); join / leave notices of the channel no longer appear in General chat.
- Rare alert: wolf howl from the game files when a rare beast is spotted (on by default).
- Map: right-click a tracked beast's pin (world map or minimap) to stop tracking it.

3.0.2
- Theme: swapping chat tabs by dragging could leave the tabs on top of each other (the theme
  re-anchored the chat dock in the middle of the game's tab layout). The dock is now left alone
  while a tab is dragged and is only moved when it is not in place.

3.0.1
- Built-in learned data (LearnedData.lua): at every data update, confirmed findings of players -
  quests and rewards, ammo vendors, places rares were seen - go into the addon itself, so every
  player on every realm gets them with the next version, even without the network. They are
  merged into your saved data once per version and relayed like your own. First batch: 3 quests
  with new rewards, 3 ammo vendors in Teldrassil, 1 Nightscreech spot.

3.0.0
- Relay between realms: the hunter network only reaches your realm, but the addon's data belongs
  to your whole account. Whatever you learn - quests and their givers, ammo vendors, places where
  rares were seen - is now passed on automatically when you play on another realm, and other
  hunters pass on theirs. Nothing to do: everyone answers a small batch when a hunter connects
  (and every 30 minutes), the records sent the longest ago first.
- Rare spawn places reported by other hunters (from any realm) are shown as extra dots when you
  select a rare on the world map.

2.9.11
- LICENSE.txt: PetSkillScout is (c) DarthRev1, all rights reserved; copying, changing or
  republishing the code needs written permission. Third-party data (AllTheThings,
  wow-classic-items) keeps its MIT licence. Every source file now carries the copyright line.

2.9.10
- Theme: the addon's minimap button no longer drops onto the minimap for ~10 s after login; with
  the square minimap it is always placed in the addon button bar.

2.9.9
- CPU: the quest tracker theme restyled the whole tracker every time any of its sections updated
  (more than ten sections, several times per frame) - about 5 ms of every second. It now restyles
  once per burst of updates.

2.9.8
- /pss cpu now also times every hook on Blizzard functions and scripts (tooltips, bags, chat,
  buffs, action buttons, quest tracker) and the chat filter, so nothing the addon runs is missed.

2.9.7
- CPU: the Auto Shot bar only changes its text and colour when they differ (the bar itself still
  moves every frame); minimap icons skip the update while you stand still; the buff pass after
  combat runs once.

2.9.6
- CPU (from /pss cpu in game): 20 frame handlers that ran on every rendered frame only to count
  time now run on timers (0.1-5 s steps): minimap icons, network, message queue, pet card
  requests, pet care, gear marks, achievements, queues, rare timers, collection, ammo, route,
  gear tab, map pins, unit frames, info bar, minimap buttons. The dungeon pet guard runs per frame
  only inside dungeons.

2.9.5
- /pss cpu: a one-minute CPU check in game. It times the addon's own frames, delayed passes and
  tooltip hooks, then prints the 10 heaviest parts to chat (handlers are restored afterwards).

2.9.4
- Hunter network: Forever names are "First Last". Your own messages coming back under your full
  name no longer list you twice (the old duplicate is removed), and other hunters keep their
  full name with the space.
- New chat tab "Hunters" (Settings > Hunter network, on): every network event appears there live -
  joins, rares seen / tamed / killed, taming queues, ammo vendors, quests found. Close the tab to
  stop it; switching the option off and on brings it back.

2.9.3
- Lower CPU: world map pin updates (beasts, rares, quests) stop while the map is closed; the
  info bar scans bags, ammo and durability every 5 s instead of every second; minimap button
  squaring every 10 s; unit frames no longer listen to the "frequent" health/power events and
  their safety refresh runs every 3 s; minimap icons update 5 times a second instead of 10.

2.9.2
- Action bars (Settings > Hunter, on): out of combat, when you learn a new rank of a spell, every
  button with an older rank gets the new one; a newly learned spell goes into the first free slot
  of the main bar (then bottom left / bottom right). Spells you removed stay off your bars.

2.9.1
- Hunter network: the minimap button and the floating icon now connect you to the network with
  your normal click to open the addon (they run "/join PSSNet1" while you are not in the channel),
  so there is no separate prompt to find. Nothing is joined without a click; never in combat.
- The Connect prompt is drawn above the main window (it was hidden behind the tabs).
- Fixed: your own messages ("Name-Realm") listed you twice in the online list.

2.9.0
- New languages: Português (Brasil) and Русский (chosen automatically on ptBR/ruRU clients).
- Performance: theme hooks (buffs, action bars, micro menu, minimap, chat, bags) now run once per
  burst instead of once per call, and buff icons are only moved when they are not already in place
  (this stopped a layout loop that used CPU every frame). The dungeon pet guard sleeps outside dungeons.
- Fixed "Interface actions failed because of this AddOn": the network Connect prompt is placed by
  screen position instead of being tied to the main window; chat is never re-fitted in combat.
- Fixed: the Connect and Feed buttons did nothing with the default "cast on key down" option.
- Pet bar (Settings > Hunter, on): out of combat a newly learned rank replaces the old one on the
  pet bar, and a new skill goes into a free ability slot. Skills you removed stay off the bar.
- Quests that are not worth it are now shown as grey "!" on the map and minimap by default.

2.8.1
- Window header: the network chip covered the last tab and cut the
  character chip. The tabs now leave room for both chips (their font
  steps down in long languages), and the character chip drops the
  coordinates when only the zone name fits.

2.8.0
- New Network tab (header network chip, or /pss net): everything the hunter
  network shares, live.
  * Online now: you and every hunter seen in the last 30 minutes, with the
    addon version (old versions marked) and when they were last heard;
    guild members in green.
  * Live feed, newest first: who joined, rare pets seen, tamed or killed,
    taming queues, ammo vendors and quests learned in game. Filters: All /
    Quests / Rares / Hunters / Other, and My events on or off. Mouse wheel
    scrolls.
  * Your share: messages sent and received, quests learned (confirmed and
    your own).
  Nothing extra is sent for the tab: it shows what arrives anyway. The
  feed lives for the session; the counters are saved.
- /pss net opens the Network tab.

2.7.1
- Hunter network in the window header: a gold "Connect" chip next to the
  character chip while you are not connected (click: the connect button
  opens right under it), and a green dot with the number of hunters online
  once you are (click: realm ranking). No need to look in Settings.

2.7.0
- Unknown quests are learned in game (Settings > Quests > Learn unknown
  quests, on by default). When you open a quest at an NPC and the quest
  database does not know it, has no quest giver position for it or lists
  other rewards, the addon notes the quest, its title, the quest giver,
  the map position and the reward items. Rewards are also noted at turn-in.
- Shared over the hunter network: records go to all hunters with the
  addon on the realm, and new players ask for them after login. A quest
  giver position counts as confirmed when two players reported the same
  spot (or you saw it yourself); far-off reports do not move it.
- Gear tab: quest rewards use these records when the database has no
  quest giver: the map button works, the tooltip says how many players
  found it or that it is not confirmed yet.
- Confirmed records will be checked and added to the addon's own data at
  the next data updates. Only quest data is sent; nothing goes to visible
  chat.

2.6.11
- Gear tab: every quest reward now has the map button. When the quest is
  not in the AllTheThings database for Forever, the button is grey and
  says so (the quest giver is unknown) instead of being missing.

2.6.10
- Square minimap: the game's rings around quest areas (made for a round
  minimap) showed as a stray oval; they are hidden now. The quest areas
  themselves still show.

2.6.9
- Gear tab: items from a quest get a map button. Hover: the quest giver,
  zone and coordinates, the level and, for a chain, how many quests it
  has (the button leads to its first step). Click: arrow to the quest
  giver and the world map on its zone. Quest givers come from the
  AllTheThings quest database; quests it does not list have no button.

2.6.8
- Fox: Trickster's Dance now shows what it does (+50% dodge chance and 30%
  faster attacks for 12 sec, 3 min cooldown). The numbers come from player
  guides and are marked as not confirmed.

2.6.7
- Fast loot (Settings > Hunter, off by default): with auto loot every item
  is taken at once and the loot window does not play its opening
  animation. If something is left (full bags, a roll, a bind
  confirmation) the window shows as usual. It switches itself off when
  FasterLoot, SpeedyAutoLoot or a similar addon is loaded.

2.6.6
- Full interface theme: chat text could run above the chat panel when the
  game put back its own chat window size; the chat window is now fitted
  into the panel again after every such change.
- Fixed "PetSkillScout: blocked: MicroMenuContainer:SetPointBase() /
  SetSize()" in combat: the flat strips behind the micro menu and the bags
  are now separate frames; nothing is added to the game's own frames.

2.6.5
- Chat text was too big with the interface font (Noto Sans is larger than
  the game's font at the same size): chat windows are now drawn about 28%
  smaller (size 14 shows as 10). The size you pick in the game (chat tab > Font Size) is still
  the base and is followed when you change it.

2.6.4
- Quest givers on the minimap: the same "!" as on the world map for quest
  givers nearby, in the rating colours (purple = worth it, yellow = normal,
  grey on request). Hover for the quests, click for the arrow. Switch:
  Settings > Quests > Quest givers on the minimap (on by default). The
  game's own yellow "!" still shows as well; addons cannot change it.

2.6.3
- Settings: the options of a section stay inside the window and scroll with
  the mouse wheel (a thin bar shows the position) instead of running off the
  bottom of the window.
- Settings: size buttons (Small ... Extra large) grow with their text, so
  long translations are no longer cut off.

2.6.2
- Data update 2026-11-05 (AllTheThings Forever database, commit 31a8fe6):
  quest prerequisites and objectives refreshed. Tomb Weed now needs Doom
  Weed first; WRIGGLE. is repeatable; first objective positions for Doom
  Weed, Tomb Weed, Coming to Terms and A Light in the Darkness.
- Pet data checked against the same commit: no changes to pet skill
  teachers, rares or beast positions since 2.6.1.
- Beast count in this README corrected to 653.

2.6.1
- Data update 2026-11-04 (AllTheThings Forever database, commit d503738):
  48 more teaching beasts for pet skills, among them the first known teachers
  of Demoralizing Screech 1-4 and Lightning Breath 6, and four beasts that
  were missing from the beast list (Kresh, Ghamoo-ra, Spawn of Hakkar,
  Deviate Crocolisk).
- Positions for 11 tameable beasts that had none, among them the Zephras
  Isle beasts and rares (Slydris, Fernfeather, Mystmane), Rekk'tilac and
  the Sewer Beast. Positions are only taken when they lie on the beast's own
  zone map.
- Quests, quest rewards and items: no changes since 2.6.0.

2.6.0
- Quest database for all of WoW Forever: 4,444 quests from the open
  AllTheThings project (MIT), updated on November 4 (launch day data).
- Is a quest worth it? Every quest is rated by experience per minute
  against a typical quest at your level and by gear upgrades among its
  rewards: purple "worth it!", normal, grey "not worth it". Experience
  comes from the game as soon as it is known (quest window, quest log,
  turn-in); time from your own play once you did the quest; until then
  both are estimates marked "~" (objectives, walking distance, dungeons,
  elites, quest log counts).
- NPC dialogs: the "!" of quests worth doing turns purple, quests not
  worth the time turn grey with "(not worth it)"; a rating line under the
  quest window; quest log titles in the same colours.
- World map: "!" markers at quest givers with quests you can take now
  (faction, race, class, level and previous quests checked); purple =
  worth it, yellow = normal, grey on request. Click: arrow to the giver.
- Optional auto-accept (off by default): only quests worth doing, or all;
  Shift at the NPC skips. Settings > Quests (new section) also switches
  ratings, markers and reminders.
- Quests tab: modes Hunter quests / In this zone / Quest log.
- Hunter quests now take giver, position, levels and faction from the
  database: corrected levels (e.g. Big Game Hunter from 28, Colonel
  Kurzen from 30) and givers; Truthseeker's Bow is quest 82208 for both
  factions; the Razorfen Kraul quest is one entry for both factions.
- Fixed: the arrow to quest givers used the wrong coordinate scale.
- Fixed: the arrow could stop working on maps without a size API.
- Install path for the live game: _forever_ (see INSTALL).

2.5.0
- New Quests tab: 24 quest chains with strong rewards for hunters
  (ranged weapons from level 7 to 60, quivers and ammo pouches,
  Rhok'delar and Ancient Sinew Wrapped Lamina, Big Game Hunter, and the
  new Forever rewards: Quilboar Blaster from Razorfen Kraul, Truthseeker's
  Bow for 25 library books). Only quests of your faction are listed.
- Filters: Available now / All quests / Done. Each row: recommended
  level, quest (title in your game language), giver and zone, dungeon /
  raid / elite / escort marks, the reward that is best for you and its
  gain in attack power, and the status read from the game.
- Reminders: when you level up and a useful chain becomes available, a
  chat line with the reward link and a short screen message; at login one
  summary line. Each chain is announced only once, never when your own
  weapon is better. The eye button hides a quest (no reminders); switch
  them off in Settings - Hunter - Quest reminders. /pss quests opens the
  tab.
- Map button opens the world map on the quest giver's zone (out of
  combat); the arrow leads to givers with a known position.
- Header tabs shrink their font when seven tabs do not fit (long
  languages).
- Levels in the quest list are recommendations from the reward item
  levels; they will be checked against the live game after the launch.

2.4.0
- Auto Shot timer: a bar from one shot to the next; the last 0.5 s
  (aiming) is marked and turns red with "Stand still!" if you move then.
- Item tooltips get a line with what the item gives you: "+14 attack
  power for you (Marksmanship)", the stat changes, "from level 40" for
  mail and items you cannot wear yet, "not for hunters" for the rest.
- Quest rewards: the best reward for your spec gets a gold frame and a
  BEST badge; when nothing is an upgrade, the one that sells best is
  marked instead.
- Loot rolls (Need / Greed) show the gain for you or "no upgrade".
- Arrows on bag items: green = upgrade now, yellow = from a higher level.
- Move mode (/pss move or Settings - Interface): drag unit frames, party,
  action bars, chat, info bar, minimap, addon buttons and the Auto Shot
  bar; right-click puts one back, Reset all puts all back. Out of combat.
- Party frames in the theme (party1-4, class colours, health and power).
- One bag: all bags in one window (the game's combined bag), in the
  theme; your old setting comes back when the option is off.
- New Hunter section in Settings with switches for all of the above.

2.3.3
- Gear tab redrawn as a clean table: column titles (slot, item, gain,
  what changes, where to get it), every block centred in its row, stat
  changes coloured (gains green, losses red), the source as "who" on top
  and "kind · place · chance" below.

2.3.2
- Gear tab: the gain is shown in attack power ("+22 attack power": all
  stats added up for your spec, as much as 22 more ranged attack power)
  instead of a percentage, and the row lists what changes against your
  item ("+9 agi · +5 sta · +68 armor"). When what you wear is better than
  anything found, the row shows your item as "yours is best".
- Melee weapon damage weighs less (hunters fight at range).

2.3.1
- Gear tab data rebuilt from the open wow-classic-items project (MIT
  licence), so the addon keeps its own licence. Sources now show the main
  source of each item: boss / rare drop with chance and dungeon or zone,
  quest, vendor or zone drop.

2.3.0
- New Gear tab: the hunter equipment advisor for WoW Forever.
  * Pick a spec (Beast Mastery, Marksmanship, Survival).
  * "Upgrades now": for every slot the best item you can wear at your level,
    compared with what you have on (gain in %), with a green mark on real
    upgrades. "Best at level N": the best items up to the realm's level cap
    (read from the client - 30 on the beta).
  * Where to get it: boss / creature drops with the drop chance and the
    dungeon, quests with level and zone, vendors, reputation needed.
  * Only realistic sources by default (quests, vendors, drops of 2% and
    more); switches for rare world drops, raid-only and PvP items. Quests
    and PvP items of the other faction are hidden.
  * Dice on a row: the next best option; hover: full item tooltip with all
    sources and the score; Shift-click: link in chat.
  * Two rings / trinkets without duplicates, two-hander vs main hand +
    off hand (dual wield from level 20), mail from level 40.
  Data: the item list, drop chances, quest rewards and vendors come from
  the open wow-classic-items project (MIT licence, Classic data); the real
  Forever stats of every item are read in game.
  Stat weights are estimates - no official numbers exist for Forever yet.
- Interface theme: addon minimap buttons now sit in their own vertical bar
  left of the minimap (Settings > Interface > Addon button bar).

2.2.6
- Quest markers redone: a small filled square on the line of the quest
  title - gold when the quest is ready to turn in, muted theme colour while
  in progress, a thin ring around the tracked quest. Click still tracks.
- Chat input row is translucent and its border lights up in the accent
  colour while you type.

2.2.5
- Rested XP is shown on the bar itself (no extra text next to it).
- Quest tracker: the round yellow quest badges are replaced by square
  theme markers ("?" ready to turn in, "…" in progress, accent border for
  the tracked quest); quest titles and objectives in the theme font with
  a shadow, accent dashes. Level colours stay.

2.2.4
- Rested XP is clear now: the XP bar turns blue while you have rested XP
  (purple without, like the game's own bar) with a light blue segment for
  the rested part; the tooltip says how much rested XP you have and
  whether it is growing right now.
- Micro menu and bag buttons in the theme: gold tiles removed, square
  theme borders, cropped bag icons, the backpack the same size as the
  bags, a flat strip behind each row.

2.2.3
- XP bar moved right above the player frame (in the gap under the buffs);
  the pet XP bar sits under the pet frame. Buff rows start above the XP
  bar and drop into its place at max level. Hover for exact numbers.
- Quest tracker in the theme: flat headers ("All objectives", "Quests"
  and the other sections) with accent text and a thin accent line instead
  of the gold header art.

2.2.2
- Bigger chat text box in every chat size (about 6-8 more lines).

2.2.1
- Chat built from three separate boxes stacked: chat text, the message
  input box (always there, the cursor appears in it when you press Enter),
  and the time / fps / gold row.

2.2.0
- Nameplates in the theme (Settings > Interface > Nameplates): flat health
  bar with a thin theme border, the accent colour marks your target
  instead of the yellow frame, flat level box, clean name font, flat cast
  bar with a cropped icon.
- Hunters: tameable beasts get a small family tag under the bar ("Bear"),
  purple for rare pets - spot what to tame from far away.

2.1.3
- Buffs and debuffs fill bottom-up: the first row sits right above the
  player frame, more rows grow upwards, debuffs start above the last buff
  row - with few auras nothing hangs high above the portrait.

2.1.2
- Chat: the text area moved up; the input box has its own row between
  the chat text and the info row, so nothing is covered while typing.

2.1.1
- Buff / debuff icons are square again (the icon gets its own square box,
  the duration sits under it).
- Chat input sits above the info row, so time / fps / gold stay visible
  while you type.
- New option: chat size (Settings > Interface), applied at once.

2.1.0
- Buffs and debuffs in the theme, above your player frame: buffs in the
  first row, debuffs above them; square cropped icons, thin border
  (debuffs in their type colour: magic blue, curse purple, poison green,
  disease brown), small duration and stack numbers. Right-click still
  cancels a buff.
- Target auras: a row above the target frame (above the tameable badge)
  with its debuffs first - yours bright, others dimmed - then its buffs,
  handy for Tranquilizing Shot. Tooltips on hover, cooldown swipe.
- Level now sits inside the bar before the name; resting and combat marks
  on the 3D portrait, so the space above the frames is free for auras.

2.0.5
- Large / XL minimap: the map picture now fills the whole square right
  after the size change.
- Addon minimap buttons keep their own look (no square backgrounds), they
  only follow the square edge.
- The main switch is now called "Full interface theme".

2.0.4
- Chat input: while you type, a solid theme box takes the place of the
  time / fps / gold row (no more text on top of text); when you finish,
  the box disappears and the row comes back.

2.0.3
- Chat tabs moved to a strip above the chat panel, flat in the theme
  colours, always visible; the active tab in the accent colour with a line
  under it. The chat text now uses the full height of the panel.
- Minimap: every button on its edge (any addon, also ones that place
  their buttons on a circle themselves) is moved onto the square edge and
  gets a square border instead of the round rim.
- XP bars under the minimap moved down a row, so coordinates that other
  addons write under the map are visible again.
- New option: minimap size (Settings > Interface), applied at once.

2.0.2
- Action bars: every icon has the same size now (round masks removed,
  icons cropped 1 px inside a thin border); cooldown, glow and pet
  autocast follow the same square; flat hover / pressed / checked states.
- Key labels small in the top right corner and shortened (c-1 -> C1,
  Mouse Button 4 -> M4); stack counts bottom right, macro names bottom.
- Pet bar centred above the action bars, buttons slightly bigger.

2.0.1
- Player frame was white until the first health change: all unit frames are
  now drawn right away (and refreshed every second as a safety net).
- 3D portraits next to the player and target frames; standard class
  colours on the bars (hunter green, mage light blue, ...).
- Minimap: works with the modern minimap (zone bar, clock, compass ring,
  zoom buttons removed; tracking, mail and difficulty moved into the
  corners). Addon minimap buttons (LibDBIcon and PetSkillScout) now follow
  the square edge instead of a circle.
- Bags and micro menu no longer overlap: bags above the info bar, micro
  menu above the bags.
- Chat: old side buttons (menu bubble, voice, quick join) and scroll bars
  removed, text kept inside the panel; info rows aligned in cells with
  dividers.
- Modern action bars: the layout is re-applied after Edit Mode.

2.0.0
- New: Full interface theme (Settings -> Interface, off by default). It
  rebuilds the game screen in the addon theme (Journal, WoW or Moonglade):
  * Unit frames: player, target, target of target and pet with flat bars,
    class / reaction colours, health in numbers and %, level and rare/elite
    marks; a PetSkillScout badge over tameable targets (family, skill it
    teaches, rare) and a happiness strip next to the pet frame.
  * Action bars: the bottom bars stacked in the centre, pet and stance bars
    above them, flat square buttons with cropped icons; gryphons, bar art,
    page arrows and the old XP bar are gone.
  * Chat panel bottom left with an info row (time, fps/ms, gold) and an
    info bar bottom right (ammo, free bag slots, durability, pet mood);
    micro menu and bags above it, tooltips anchored there, item tooltips
    get a border in the item quality colour.
  * Square minimap top right with the zone name, mouse wheel zoom, XP bar
    (with rested XP) and pet XP bar under it.
  * Flat panels for Blizzard windows, tooltips and chat, and the Noto Sans
    interface font.
  Every part has its own switch. Switching a part off (or picking the
  Classic theme) needs a reload; the addon asks with a one-click button.
  Everything is built out of combat; nothing protected is called in combat.
  Switches itself off with ElvUI, Tukui, GW2 UI and similar; the bars part
  is off with Bartender4 or Dominos.

1.8.0
- New theme: Moonglade - deep night blue with moonsilver accents. Settings ->
  Theme -> Moonglade. Pet models, rank pips, highlights and the card window
  all follow the new colours.
- The rank legend now says "filled = learned" so it fits every theme.

1.7.2
- Fixed "PetSkillScout has been blocked from an action only available to the
  Blizzard UI": the addon no longer joins the network channel by itself and no
  longer registers the combat log. A "Connect to the hunter network" button
  appears once after login: one click joins (the game then rejoins the channel
  at every login). Also in Settings > Hunter network > Connect.
- Channel join / leave notices of the network are hidden from chat.
- Passport "Screenshot" now hides the buttons for 5 seconds so you can press
  your screenshot key.
- If the game ever blocks an action again, the addon prints which one.

1.7.1
- 3D models in the Beasts details, rare tiles, looks, pet card and passport are
  no longer zoomed in too close: the camera starts further back.
- Mouse wheel zooms the large model views (Beasts details, pet card, passport);
  the zoom is remembered.

1.7.0
- Realm showcase: who on the realm has which pet look, with their pet cards.
- Training points planner with presets and "missing ranks to the route".

1.6.1
- Beasts: new sort "nearest" (now the default). The list is ordered by the
  distance from you to each beast's closest spawn point, other zones of your
  continent by straight-line distance, other continents last. Each row shows
  the distance, and the order follows you while the window is open. Works with
  every filter, e.g. Skill: Bite, Rank: 6 lists the closest teachers first.

1.6.0
- Hunter network on the whole realm (hidden channel): rare sightings, kills,
  ammo vendors, taming queues, rankings; notice when a newer version exists.
- Pet cards in chat (click to see the 3D card) and the pet passport for screenshots.
- Taming queue at rare spawns with an on-screen panel and "Your turn".
- New Collection tab: 144 pet looks, 20 achievements, guild / realm ranking.
- Header tabs size themselves to the language; the character chip shows level and zone.

1.5.0
- New Route tab: plan which skill ranks to learn, the addon picks the teaching
  beasts and orders them by distance; "Fill from my pet", "Pick another beast",
  arrow to the next stop, stops on the minimap, progress messages.
- Ammo: count on the My Pet card and in the minimap button tooltip, low /
  almost out / empty warnings, dungeon check, nearest ammo vendor or town with
  an arrow (Settings > Ammo, /pss ammo). Ammo vendors are learned and shared.
- Rare respawn timers on the rare tiles (hover for details), a "Respawn" sort,
  an alert when the window of a wanted rare opens, kills shared with the guild.
- Taming a rare marks it as tamed in the collection.

1.4.0
- New interface layout, the same in all three themes (Journal, WoW, Classic):
  compact header with tabs Beasts / Rare Pets / My Pet, a character chip
  (click to refresh) and a gear button for Settings. Esc closes the window.
- Beasts: Beast Search and Atlas merged into one tab. Search, quick filters
  (Fast, Rare, Teaches a skill, For my pet), family / skill / rank dropdowns,
  sort. List on the left, details on the right: 3D model, level, attack speed,
  zone, spawn count, the skills it teaches with rank dots and whether your pet
  already knows them; buttons Guide with arrow, On the map, 3D view, Track.
- Rare Pets: collection progress, tile grid with 3D models, badges (Tamed,
  Wanted, Not tamed, New in Forever, Elite), last sighting, distance and
  direction to rares in your zone. Modes: Nearby / By zone / By level.
- My Pet: pet card with 3D model, happiness, loyalty and training points bars,
  best food and a Feed button; skills with rank dots, the next rank and when it
  becomes available, "Where to learn" jumps to the Beasts tab; stable pets as cards.
- Settings page with live preview of the tooltip and the rare alert.
  New options: window size, remember position, rare icon size, chat message
  on/off, tooltip skills / last sighting on/off, Feed button: when hungry /
  always / never.
- Beasts tracked from the Beasts tab get world-map and minimap pins.
- Minimap button (left click: open, right click: settings, drag: move around
  the minimap). The old floating icon is now optional (Settings > General).
- Shared rare sightings: hunters with PetSkillScout in your guild or group see
  the rares you spot and you see theirs ("Name saw it 5 min ago" on rare tiles
  and map tooltips). Chat message for rares seen by others: wanted / all / never.
  Uses hidden addon messages only; can be switched off in Settings > Alerts.
- Pet in dungeons (Settings > Pet in dungeons): warning + "Pet: stay" / "Pet: to me"
  buttons when you drop from a height in a dungeon or your pet fights far away;
  two key bindings for these commands.
- After-jump helper: the Stay button (and its key) changes to Stay -> Dismiss
  pet -> Call pet, so you press the same key three times and the pet appears
  next to you without running through the dungeon.
- Reminder when you enter a dungeon with your pet in aggressive mode, with a
  "Defensive mode" button.
- Quiet mode: only sound and text, no buttons on screen.
- My Pet card uses the Forever pet API (C_PetInfo): happiness with damage %,
  loyalty, training points, experience, health. Secret values are never compared.

1.3.0
- New: Atlas of all 648 tameable beasts with attack speed (AtlasData.lua,
  mmonster Forever map data; 537 with spawn coordinates).
- New: tooltip info on tameable beasts, navigation arrow, minimap icons,
  rare sighting log, pet care (happiness reminder, diet, best food, Feed button).
- Pet food data: Foods.lua (AzerothCore item_template FoodType/ItemLevel).
- Fixed in testing: the tooltip class check, the arrow distance format and a
  Feed button that could fire twice per click.

1.2.2
- Smaller rare icons on the world map (16 px, 20 px when selected; was 22/26).

1.2.1
- Map icons, spawn dots and outlines are drawn one strata above the world map
  at frame level 9000+, so other addons' pins and map overlays cannot cover them.
- Rare icons also match the open map by zone name when the client's map IDs
  differ from the classic ones.
- New /pss mapdebug command.

1.2.0
- Rare pets are always shown on the world map with a family icon; clicking an
  icon shows the spawn area (spawn points and outline) like RareScanner.
- Rare alert pop-up with a 3D portrait of the spotted rare.
- Rare catalogue 66 -> 82: added Mokwa, Raluk, Jorul, Mowgh, Kackle, Koartul,
  Carrodin, Zopilote and the Forever rares Shal'ma, Fernfeather, Nightscreech,
  Ghostfang, Matriarch Bristlefur, Coldrasp, Mystmane, Slydris.
- RareSpawns.lua: spawn points for 41 rares not in Database.lua, from the
  mmonster Forever map (Forever beta data), converted to zone coordinates.
- Coordinates of the 263 database beasts were checked against the same Forever
  data in 37 zones: they agree (typical difference 1-2% of the zone map; the
  three largest centre differences come from very spread-out spawns whose
  areas match).
- Zone map IDs for new Forever zones (Zephras Isle) are learned in game.
- Map pins keep a fixed on-screen size when the map is zoomed.

1.1.3
- Beast Search: every record now has an NPC ID and display ID, so every
  "Model" button opens a model. Added IDs for Mother Fang (471), Giant Surf
  Glider (5432) and Bloodaxe Worg (9696).
- Removed a duplicate "Scorpion" (Durotar, Claw 1) record without coordinates;
  it is the Scorpid Worker (3124), which is already listed with spawn points.
- Stable pets: the summoned pet's model is rendered directly from the pet unit,
  so it works even for stable records without IDs.
- The active pet's creature ID is read from its GUID (accepted only for known
  beasts) and saved to stable records captured from tooltips.

1.1.2
- Fixed 3D models of rare pets: 25 of 66 rares had no NPC ID at all
  ("No NPC ID in this database entry"). All 66 now have NPC IDs checked
  against the AzerothCore database by name and level.
- New DisplayIDs.lua with display IDs for all 292 beasts (database + rares).
  The preview loads the display first, so a model no longer depends on the
  creature already being in the client cache.
- Fixed the loader replacing a visible model: on clients without GetModel or
  OnModelLoaded it swapped a working display model for a blank SetCreature
  after 1.5 s. It now checks GetModelFileID/GetModel and keeps the display
  when the client cannot tell.
- SetCreature fallback retries up to 4 times (~6 s) while the creature cache loads.
- Fixed wrong display ID for Blind Hunter (1566 -> 4735).
- Rare radar now matches all 66 rares by NPC ID (any client language).
- NPC IDs saved by builds before 1.1.0 (they were zone IDs) are cleared once.
- Model caption for rares shows family and level instead of "Skill Rank ?".

1.1.1
- Fixed family names: the database, filters and pet tab now use the client
  names Scorpid, Tallstrider, Wind Serpent and Crocolisk. Before, the family
  filter found nothing for Crocolisk, only 1 of 16 Wind Serpents, and the
  "Available family skills" panel was empty for 4 families.
- The pet's family is mapped to the database key also on translated clients.
- Family skill lists updated for Forever: Bat Sonic Blast, Bear Swipe/Dash,
  Cower for all families, Growl (trainer) for all families, Fox and Core Hound added.
- New skills in the search: Sonic Blast and Lava Breath.
- Full rank tables for all 25 searchable skills (pet level, training points);
  shown above the results. "Find rank" now also offers ranks without known beasts.
- Added Furious Howl rank 4: Bloodaxe Worg, Blackrock Spire (WCLBox).

1.1.0
- Fixed: rare radar read the zone ID from creature GUIDs instead of the NPC ID,
  so rares with a known NPC ID were never announced and wrong IDs were saved.
  Rares are now matched by NPC ID first, which also works on non-English clients.
  (Wrong IDs saved by older versions are overwritten the next time you see the rare.)
- Fixed: "Find rank" for a skill the pet does not have showed an empty list.
  The rank filter now has an "All" option.
- Fixed: the stable "Model" button never appeared; selecting a stable pet now
  updates the "Selected" panel.
- Fixed: the stable tooltip fallback was never hooked.
- Fixed memory leak: result rows and the My Pet tab recreated all their frames
  on every refresh (WoW never frees frames). Widgets are now pooled.
- Performance: map pins are re-laid only when the map, its size or the tracked
  list changes; nameplate polling runs only on clients without nameplate events;
  bursts of pet events trigger a single scan.
- Map button no longer ticks "Track" by itself; the selected beast's pins are shown
  while it is selected. Pins no longer draw above dropdowns and other windows.
- Results show up to 40 matches with a "Showing N of M" note (was a silent 14).
- Dropdown check marks follow the live filters.
- Launcher no longer swallows the first click after dragging.
- Removed hard-coded English/Ukrainian strings; all new text in 9 languages.
- Removed the in-game donation button (Blizzard add-on policy allows donation
  links only on the download page); the link is in this README and the .toc.
- Removed dead code (unused progress tracking, distance text, duplicate helpers).
- One version number everywhere.
