# STAR WARS – GALACTIC FRONT
## Gameplay direction — Defilade-inspired tactical RTS

### Creative direction
A classic isometric real-time tactics game set in a Star Wars-inspired galactic conflict. The core experience is close to Defilade's squad-level battlefield simulation: the player commands squads and combined-arms units, while individual soldiers make local tactical decisions. Art and visual polish are deliberately postponed.

This project must implement its own code, systems, names and assets. Defilade is a gameplay reference, not a source to copy.

### Core loop
1. Reconnoitre the battlefield and identify objectives.
2. Organise infantry into squads and fire teams.
3. Issue movement, attack-move, secure-area, hold, retreat and waypoint orders.
4. Squads advance from cover to cover; one fire team can suppress while another manoeuvres.
5. Capture and hold strategic positions.
6. Maintain reinforcements, ammunition and forward supply.
7. Adapt to an enemy commander that scouts, concentrates forces, attacks, withdraws and changes approach based on what it has observed.

### Essential gameplay systems (priority order)
**P0 — Tactical command**
- Isometric camera pan, zoom and rotation.
- Select an individual, a squad, multiple squads or a vehicle.
- Create squads, split/join fire teams, hotkey groups.
- Orders: Move, Attack Move, Secure Area, Hold, Stop, Retreat, Smoke, Fire At Will / Hold Fire.
- Waypoints and formation facing/orientation.

**P1 — Squad behaviour**
- Squads have cohesion, morale, ammunition, suppression and casualty state.
- Fire-team bounding: one team provides covering fire while the other moves.
- Units move cover-to-cover rather than running in a straight line to the destination.
- Formation selected automatically from terrain and threat, with optional manual choice.
- Soldiers can become pinned, seek better positions, fall back or regroup.

**P2 — Cover and combat simulation**
- Cover is evaluated from geometry, height, material, direction of incoming fire and exposure.
- Distinguish concealment from ballistic protection.
- Soldiers crouch, go prone, peek around corners, vault low obstacles and use trenches/buildings.
- Line of sight, weapon range, accuracy, projectile travel, suppression and reload/ammunition.
- Explosions cause reactions; nearby fire can pin units.
- Cover positions are dynamic: wrecks, damaged structures and terrain can change during battle.

**P3 — Wounded, rescue and field support**
- Wounded soldiers may crawl to safety and call for a medic.
- Medics stabilise and evacuate casualties; nearby soldiers can attempt rescue if safe.
- Rescue attempts are interruptible and depend on threat and route.
- Recovery is not instant: casualties, lost specialists and damaged morale have lasting consequences.

**P4 — Vehicles and combined arms**
- Transports carry and unload infantry; crews can abandon disabled vehicles.
- Armour has facing, line of sight, weapon arcs, mobility damage and ammunition.
- Vehicles can support infantry advances and use terrain for hull-down positions.
- Mortars, heavy weapons, anti-armour teams and air support have distinct deployment and setup needs.

**P5 — Tactical commander AI**
- AI decisions are based on information its units have actually observed, not omniscient knowledge.
- Scouts locate objectives and enemy forces.
- AI forms groups, chooses routes and synchronises attacks.
- It withdraws when outmatched, reinforces threatened sectors and may probe another approach.
- It protects logistics and attempts to disrupt the player's supply.

**P6 — Strategic layer**
- Capture points and changing front lines.
- Reinforcements, manpower, ammunition and supply routes.
- Forward bases and field construction should support the frontline, not replace tactical combat as the main attraction.
- Scenario objectives and victory conditions.

### Star Wars translation
- Republic / Imperial / Separatist / Rebel forces are possible faction themes.
- Blaster infantry, specialist teams, droids, walkers, repulsor vehicles and support craft should preserve the same tactical roles.
- Blaster fire, shields, ion weapons and droid resilience change the simulation parameters but do not remove the importance of cover, suppression, positioning and logistics.
- Avoid simply reskinning modern weapons; build distinct tactical identities for each faction.

### First playable milestone
One compact isometric battlefield, two opposing infantry factions, squad selection, group assignment, move and attack-move orders, cover scoring, line of sight, suppression, morale and an enemy AI able to advance and withdraw. No base-building requirement in the first milestone. Use placeholder shapes and debug overlays.

### Explicit non-goals for the first prototype
- Final art, detailed character models, cinematic effects or polished animation.
- Multiplayer.
- Large campaign or galaxy map.
- Complex economy or extensive base-building.
- Large unit counts before squad AI and pathfinding are reliable.

### Technical principles
- Godot 4.x is the target engine.
- Separate simulation logic from presentation so gameplay can be tested independently.
- Use data-driven unit, weapon, cover and faction definitions.
- Build deterministic, inspectable AI decisions with debug reasons (e.g. "pinned by incoming fire", "moving to hard cover", "retreating due to low cohesion").
- Profile pathfinding and squad updates before increasing battlefield scale.
