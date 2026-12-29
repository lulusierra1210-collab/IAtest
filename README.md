# Star Wars â€” Galactic Front

Prototype RTS tactique 2D sous Godot 4. Le jeu met l'accent sur les ordres d'escouade et les rÃ©actions locales des soldats : dÃ©placement, prise de couvert, tir, suppression et pertes.

## Lancer

Ouvre ce dossier dans Godot 4.3 ou plus rÃ©cent, puis lance `scenes/battlefield.tscn` (ou le projet). Aucun asset externe n'est requis : le prototype dessine ses unitÃ©s et son terrain avec des formes simples.

## Commandes

- `1` / `2` : sÃ©lectionner une escouade de la RÃ©publique
- Clic gauche sur un soldat bleu : sÃ©lectionner son escouade
- Clic droit : donner un ordre de dÃ©placement; les soldats tirent automatiquement sur les ennemis Ã  portÃ©e
- `R` : recommencer la bataille

## Ã‰tat du prototype

La bataille utilise des formes de remplacement, deux escouades de clones contre deux escouades de droÃ¯des, des couverts simples et une IA d'avance automatique. Les unitÃ©s se dÃ©placent et tirent individuellement, contournent les obstacles, se mettent Ã  couvert sous le feu et rechargent leurs armes. Les armes, valeurs et rÃ¨gles sont provisoires; cette base sert Ã  Ã©prouver la boucle tactique avant d'ajouter la camÃ©ra isomÃ©trique, les rÃ´les de soldats et les systÃ¨mes de soutien.

