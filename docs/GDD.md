# Game Design Document

> Ce GDD décrit le profil optionnel `manor.project.json`. Le profil Rojo par défaut est vierge.

## Pitch (1 phrase)
Un monstre humain infiltré traque deux à quatre survivants dans un manoir instable où les pièces changent dès qu'on les quitte du regard.

## Joueur cible
Amis jouant ensemble, rechercheurs d'horreur sociale, coopération et situations de tromperie imprévisibles.

## Boucle centrale
Le serveur attend trois à cinq joueurs, lance un compte à rebours, attribue secrètement un monstre et place les autres joueurs dans le manoir. Après une courte préparation, les survivants partagent leurs trouvailles et accomplissent dans l'ordre : rétablir le courant avec trois fusibles, ouvrir le caveau avec trois cartes, alimenter la sortie avec trois modules, puis s'échapper. Le monstre se mêle au groupe sous forme humaine, choisit ses moments pour se transformer et attaque au contact. Les manches se terminent quand tous les survivants sont morts ou évadés, ou quand le temps est écoulé.

Le manoir contient six espaces reliés par des portes interactives, dont le passage vers le caveau reste physiquement verrouillé jusqu'à l'étape correspondante. Des pièces changent lorsqu'elles ne sont observées par aucun survivant et qu'aucun joueur n'est trop proche.

## Contrôles
- Clavier/souris : Maj pour sprinter, T pour se transformer (monstre), clic gauche pour attaquer (monstre), ProximityPrompt pour interagir.
- Manette : clic stick pour sprinter, Y pour se transformer, gâchette droite pour attaquer.
- Tactile : boutons d'action discrets pour sprint, transformation et attaque; interaction via ProximityPrompt.

## Rétention
- J1 : nouvelles configurations du manoir, suspicions et réactions entre amis.
- J7 : amélioration des stratégies de coopération, du bluff et de l'usage des capacités du monstre.

## Progression et économie
Prototype sans monnaie ni progression permanente. Progression par manche: objets partagés, missions, transformations et fuite.

## Monétisation (lisible, sans pression abusive)
Aucune monétisation dans le prototype.

## Risques d'exploit
| Système | Exploit possible | Parade serveur |
|---|---|---|
| Transformation | Transformation répétée | Durée limitée, rôle et recharge côté serveur |
| Attaque | Attaque hors portée ou à travers un mur | Distance, rôle, forme monstrueuse, ligne de vue et cooldown validés |
| Regarder le monstre | Forcer des terreurs | Direction, distance et Raycast contrôlés côté serveur |
| Missions | Faire avancer les objectifs sans item ou dans le désordre | Inventaire partagé et ordre des étapes calculés côté serveur |
| Portes | Déclencher une porte à distance ou hors manche | Rôle, état de manche, distance, visibilité et fréquence validés côté serveur |
| Sortie | Fuir sans terminer | Déverrouillage de la mission finale obligatoire |

## Périmètre du prototype
Une map versionnée Rojo, un monstre joueur contre deux à quatre survivants, six espaces, transformations de pièces, portes ouvrables, trois étapes d'objectifs coopératifs, interface temporaire, contrôles clavier/manette/tactile et manches automatiques. Pas de monnaie, de sauvegarde ou de contenu payant.

## Métriques de décision et critère d'arrêt
| Métrique | Seuil pour continuer | Seuil d'arrêt |
|---|---|---|
| Rétention J1 | >= 25 % | < 10 % |
| Durée de session moyenne | >= 15 min | < 8 min |
| Conversion (achats / joueurs) | Sans monétisation | Sans monétisation |

Le prototype n'est pas considéré comme validé avant un playtest multijoueur dans Roblox Studio, incluant la vérification des contrôles tactiles/manette et du parcours complet des missions.
