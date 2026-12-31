# Star Wars — Galactic Front

Prototype RTS tactique isométrique sous Godot 4. Le jeu met l'accent sur les ordres d'escouade et les réactions locales des soldats : déplacement, prise de couvert, tir, suppression et pertes.

## Lancer

Ouvre ce dossier dans Godot 4.8 ou plus récent, puis lance `scenes/battlefield.tscn` (ou le projet). Aucun téléchargement n'est requis : les textures et les sons sont fournis dans `assets/`. Quatre missions sont disponibles; après chaque résultat, appuie sur `N` pour passer à la suivante.

## Commandes

- `1` à `4` : rappeler un groupe de contrôle
- `Ctrl` + `1` à `4` : mémoriser la sélection actuelle
- `Ctrl` + `A` : sélectionner toutes les escouades de clones
- Clic gauche sur un soldat bleu : sélectionner son escouade
- Glisser le clic gauche : sélectionner plusieurs escouades
- `Maj` + clic gauche ou glisser : ajouter des escouades à la sélection actuelle
- `Ctrl` + clic gauche ou glisser : ajouter ou retirer des escouades de la sélection
- Clic droit : avancer et engager; sur une escouade ennemie, concentrer les tirs
- `M` puis clic droit : marche forcée, sans s'arrêter pour tirer ni s'abriter
- `X` : halte sur place
- `Maj` + clic droit : ajouter un waypoint à l'ordre de déplacement
- `E` puis clic gauche : lancer une grenade (`Maj` pour enchaîner, clic droit ou `Échap` pour annuler)
- Molette : zoomer; clic du milieu, `ZQSD` (AZERTY) / `WASD` (QWERTY) ou flèches : déplacer la caméra
- `F` : recentrer la caméra sur le groupe d'escouades sélectionné
- `H` : tenir la position; `T` : repli vers le point de départ
- `G` : basculer entre feu libre et tir suspendu
- `L` : lancer le rechargement des armes entamées
- `Y` : le chef rallie son escouade et réduit sa suppression (recharge de 24 s)
- `O` : ordonner aux escouades sélectionnées de capturer le point
- `C` : faire défiler les formations ligne, colonne et coin pour toutes les escouades sélectionnées; leur orientation suit le déplacement et les postes prévus apparaissent au sol, celui du chef en orange
- `Échap` : annuler la visée de grenade, sinon désélectionner toutes les escouades
- `F1` : afficher ou fermer le guide des commandes
- `F2` : choisir une mission; `←` / `→` parcourent les missions, `Entrée` lance celle qui est affichée
- `Espace` : mettre la simulation en pause; `V` : vitesse normale ou double
- `F3` : afficher ce que fait chaque clone (avance, tire, cloué, recharge…)
- `K` : couper ou rétablir le son
- Clic gauche sur la mini-carte : déplacer la caméra
- `R` : recommencer la bataille
- `N` : lancer la mission suivante après le résultat

## État du prototype

La bataille se joue sur un terrain en tuiles isométriques, deux escouades de clones contre deux escouades de droïdes, un poste de contrôle à capturer et des couverts distincts : murs, sacs de sable, caisses et bunkers. Les droïdes marchent sur le poste et le tiennent : ils n'attaquent que les clones qui s'en approchent, et se replient sous une forte suppression ou après de lourdes pertes. Capturer puis tenir le poste pendant la durée propre à la mission permet de gagner; l'interface indique aussi combien de clones et de droïdes occupent la zone. Un chronomètre affiche la durée de la bataille. En combat, les deux équipes de tir alternent entre progression et appui-feu. Les unités se déplacent et tirent individuellement, contournent les obstacles et cherchent un couvert qui masque les tirs ennemis. Les armes ont des munitions et un temps de rechargement. Les barres de vie individuelles et les traces de tirs rendent les échanges plus faciles à suivre. Un soldat blessé reste secourable pendant 18 secondes. Un clone à terre rampe vers le médecin, ou vers un abri; le médecin met 2,5 secondes à le relever, et secourt aussi les autres escouades. Chaque escouade de clones a un chef. La première comprend aussi un médecin, des soldats à courte et longue portée, et deux soldats lourds. Le médecin soigne ses alliés sans prendre part au combat. Le chef aide les soldats proches à récupérer de la suppression; avec `Y`, il peut rallier son escouade pour réduire immédiatement la suppression, puis doit attendre 24 secondes. Si le chef tombe, la cohésion baisse et le ralliement devient indisponible. Le joueur peut tenir sa position ou ordonner un repli; un indicateur résume l'effectif, les blessés et la suppression de l'escouade. Le bilan final détaille aussi survivants et blessés pour chaque escouade. Une étiquette au-dessus des escouades de clones affiche effectif et cohésion; les droïdes visibles n'indiquent que les contacts repérés. Les statistiques provisoires des rôles se trouvent dans `data/unit_profiles.json`, et le nom de mission, le nom du point de contrôle, la carte et les compositions figurent dans `data/first_battle.json`. La caméra isométrique peut se déplacer et zoomer. Les formations ligne, colonne et coin suivent la direction du déplacement; des repères translucides montrent les places prévues des soldats sélectionnés, avec le chef en orange. Toutes les escouades sélectionnées adoptent la même formation quand le joueur la fait défiler. Plusieurs escouades peuvent recevoir le même ordre. Les armes, valeurs et règles sont provisoires; cette base sert à éprouver la boucle tactique avant d'ajouter des graphismes plus aboutis et les systèmes de soutien.

Les missions 2, 3 et 4 déclenchent des renforts à des moments précis. Le compte à rebours précise leur camp, et l'élimination des droïdes ne termine pas la bataille tant qu'une vague ennemie reste programmée. La mission 4 impose une prise puis 60 secondes de défense du relais sous trois vagues ennemies; un détachement de clones rejoint aussi le combat et se sélectionne à son arrivée.

Le brouillard de guerre obscurcit les zones jamais explorées et assombrit les zones déjà connues hors de vision, sur la carte comme sur la mini-carte. Il masque les droïdes hors de portée visuelle ou derrière un couvert opaque. Les éclaireurs de la mission 3 repèrent les ennemis à plus grande distance. Après la perte de vision, les dernières positions détectées restent marquées en orange pendant 9 secondes; ces repères ne peuvent pas être ciblés.

## Textures

Les images sont dans `assets/textures/`. Pour changer un visuel, remplace le PNG en gardant son nom, puis ouvre le projet dans Godot pour le réimporter. Si une image manque, le jeu dessine une forme simple à la place.

| Fichier | Contenu | Taille d'origine |
| --- | --- | --- |
| `ground.png` | sol, doit se raccorder bord à bord | 512 × 512 |
| `<obstacle>_top.png`, `<obstacle>_side.png` | `sandbag`, `crate`, `wall`, `bunker` | 128 × 128 et 128 × 64 |
| `units/republic_<rôle>.png` | soldat tourné vers la droite, pieds en bas au centre, fond transparent | 48 × 64 |
| `units/droid.png`, `units/droid_heavy.png` | automates, même format | 48 × 64 |
| `relay.png` | mât du point d'objectif | 64 × 96 |

Les rôles sont `leader`, `medic`, `long`, `short`, `heavy` et `scout`; `republic.png` sert aux autres. Une image plus grande fonctionne si elle garde les mêmes proportions. Les textures fournies sont originales et fabriquées par `python3 tools/generate_textures.py` (Pillow et numpy) : relancer ce script écrase les PNG remplacés à la main.

## Grenades

Dans une escouade standard, les trois soldats à arme longue et les trois à arme courte portent une grenade chacun. Le chef, le médecin, les lourds, les éclaireurs, les fusiliers de renfort et les droïdes n'en ont pas. Après `E`, le porteur disponible le plus proche de la cible lance. L'explosion touche tout le monde dans son rayon, clones compris. Les murs et bunkers arrêtent le souffle; les sacs de sable et caisses l'atténuent seulement s'ils sont entre le point d'impact et le soldat. Les valeurs, provisoires, sont dans `data/grenade.json`; le nombre de grenades par rôle est dans `data/unit_profiles.json`.

## Couvert et déplacement

Un soldat fortement supprimé rejoint un abri proche s'il en existe un, et y reste jusqu'à ce que la pression retombe. Un tireur collé à un sac de sable ou à une caisse tire par-dessus sans pénalité, alors que la cible située derrière reste protégée. Les soldats contournent les obstacles par leurs coins (`scripts/navigation.gd`). Une escouade repliée riposte une fois arrivée. Les soldats gardent leurs distances entre eux, et cessent d'avancer quand un ennemi à leur portée est à moins de 115 px. Plusieurs escouades envoyées au même endroit se placent côte à côte.

## Sons

Les effets de `assets/sounds/` sont originaux et fabriqués par `python3 tools/generate_sounds.py` (numpy) : relancer ce script écrase les fichiers WAV remplacés à la main. Si un fichier manque, le jeu reste muet pour ce son.

## Difficulté

Les simulations servent de repère : foncer sur le poste sans autre ordre réussit aux missions 1 et 2 et échoue aux missions 3 et 4; avec grenades et ralliement, les quatre missions se gagnent. La première mission est volontairement indulgente.

## Tests

```
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd
```

Ils chargent les quatre missions, vérifient les trajets, le couvert, les grenades et les entrées clavier, puis jouent chaque bataille jusqu'au bout. GitHub les lance à chaque envoi (`.github/workflows/tests.yml`). Après toute modification du code, lance-les : un script GDScript qui ne compile pas donne un écran vide.

## Modifier le scénario

Dans `data/first_battle.json`, `title` définit le nom de mission. `objective` contient `name`, `x`, `y`, `capture_radius` et `hold_seconds`. Chaque élément de `cover` est `[x, y, largeur, hauteur, type]`; les types visuels disponibles sont `wall`, `sandbag`, `crate` et `bunker`. Chaque entrée de `squads` définit `team` (`player` ou `enemy`), `name`, `center`, `count` et `role`. Le tableau facultatif `unit_roles` précise les rôles soldat par soldat, par exemple `["leader", "medic", "heavy"]`. Les rôles disponibles sont `leader`, `medic`, `scout`, `long`, `short`, `rifle` et `heavy`. La difficulté se règle à la racine du scénario : `enemy_damage_multiplier` (0.5 à 2.0), `enemy_retreat_suppression` (0.68 par défaut; plus haut, les droïdes décrochent moins) et `enemy_retreat_strength` (part de l'effectif sous laquelle une escouade se replie, 0.4 par défaut). Les valeurs des armes sont dans `data/unit_profiles.json`. Les meilleurs temps et le nombre de victoires sont sauvegardés dans `user://galactic_front_progress.cfg`.

Le tableau facultatif `reinforcements` programme des vagues avec `time` (secondes depuis le début), `team`, `name`, `center`, `count` et `role` (`rifle` ou `heavy`).

Les sacs de sable laissent passer 55 % des dégâts, les caisses 70 %. Plusieurs couverts bas s'additionnent. Les murs et bunkers bloquent la vision et les tirs.
