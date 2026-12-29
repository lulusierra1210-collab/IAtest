# STAR WARS – GALACTIC FRONT
## Première faction terrestre : Grande Armée de la République

### Direction générale
La République est la première faction terrestre développée pour le prototype. Le jeu privilégie des forces limitées, des escouades cohérentes et des décisions tactiques importantes plutôt qu'un grand nombre d'unités.

Le joueur commande principalement des escouades. Les clones exécutent les ordres collectivement, tout en prenant des décisions locales : chercher un couvert, conserver la cohésion, se mettre à l'abri sous le feu, recharger et réagir aux pertes.

### Principes de conception
- Une escouade standard compte 10 soldats.
- Chaque soldat est simulé individuellement au sein de l'escouade.
- Les rôles et équipements doivent être lisibles et avoir une utilité tactique.
- Les pertes, blessures, munitions et états de suppression ont un impact réel.
- Le déplacement tactique et la recherche de couvert doivent être autonomes et fiables.
- Les spécialistes sont intégrés aux escouades plutôt que multipliés en unités isolées.

### Escouade standard de clones – composition de référence

Effectif total : 10 soldats.

| Rôle | Nombre | Équipement / fonction |
|---|---:|---|
| Chef d'escouade | 1 | Commandement et coordination ; pas de grenade |
| Médecin | 1 | Soins et stabilisation des blessés ; pas de grenade |
| Soldat à arme longue | 3 | Combat à distance ; une grenade chacun |
| Soldat à arme courte | 3 | Combat rapproché ; une grenade chacun |
| Soldat à arme lourde | 2 | Appui et puissance de feu ; pas de grenade |

Total : 10 soldats, dont 6 porteurs de grenades.

La distinction exacte entre les catégories d'armes longues et courtes, ainsi que les modèles d'armes lourdes, reste à définir avec l'utilisateur. Ne pas attribuer arbitrairement des armes précises avant cette validation.

### Rôles tactiques et comportements attendus

#### Chef d'escouade
- Reçoit et transmet les ordres du joueur.
- Coordonne la progression et le maintien de la cohésion.
- Peut donner des consignes simples aux membres ou groupes de l'escouade.
- Son état peut affecter la coordination si l'escouade le perd.

#### Médecin
- Se déplace en tenant compte de la sécurité et de la proximité des blessés.
- Peut stabiliser un soldat neutralisé ou blessé selon le système de santé à définir.
- Ne doit pas se précipiter au milieu des tirs : recherche de couvert et évaluation du danger prioritaires.
- N'est pas équipé de grenade.

#### Trois soldats à arme longue
- Constituent la composante de tir à distance.
- Privilégient les lignes de vue et les positions de tir adaptées.
- Peuvent couvrir la progression des soldats à arme courte.
- Chaque soldat dispose d'une grenade.

#### Trois soldats à arme courte
- Constituent la composante de combat rapproché et de progression.
- Sont adaptés aux couverts rapprochés, aux bâtiments et aux manœuvres de contournement.
- Peuvent avancer pendant que les autres soldats assurent la couverture.
- Chaque soldat dispose d'une grenade.

#### Deux soldats à arme lourde
- Fournissent l'appui-feu et la suppression.
- Cherchent de préférence des positions stables avec un bon champ de tir.
- Leur déplacement peut être plus lent ou leur mise en position plus longue, selon l'arme retenue.
- Aucun des deux ne porte de grenade.

### Mécaniques communes à prototyper
1. Sélection et commande d'une escouade de 10 soldats.
2. Déplacement avec maintien de la cohésion et gestion des rôles.
3. Recherche et évaluation automatiques des couverts par chaque soldat.
4. Ligne de vue, visibilité et choix de cible.
5. Tir, rechargement, munitions et gestion des grenades.
6. Suppression et réaction au feu.
7. Blessures, neutralisation, soins et évacuation.
8. Ordres de progression, maintien de position, couverture et repli.
9. Coordination entre éléments de l'escouade : progression sous couverture et appui lourd.

### Échelle initiale de test
- Une escouade standard complète de 10 clones comme première unité jouable.
- Une carte compacte avec plusieurs types de couvert.
- Une force ennemie simple pour tester les comportements tactiques.
- Ajouter plusieurs escouades seulement lorsque la première fonctionne correctement.

L'effectif de 10 est la composition de référence décidée pour l'escouade standard. Le nombre d'escouades simultanées reste à équilibrer en jeu.

### Autres familles d'unités à étudier ultérieurement
- Reconnaissance : observation, détection et contournement.
- Commandos : opérations spécialisées et missions à haut risque.
- Variantes d'appui : à envisager sans dupliquer inutilement les rôles déjà présents dans l'escouade standard.

### Hors périmètre initial
- Véhicules lourds et aviation.
- Construction de base et économie complexe.
- Grand catalogue d'unités.
- Arbre technologique complet.
- Direction artistique finale.

### Ordre de développement recommandé
Commencer par une escouade standard de 10 clones. Implémenter et tester les déplacements individuels, la cohésion, les couverts intelligents, les tirs, les grenades, la suppression et les blessures avant d'ajouter d'autres familles d'unités.
