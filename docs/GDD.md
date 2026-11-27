# Game Design Document

> Rempli avec `/new-game-plan <idée>`. Reste court : 2 pages maximum.

## Pitch (1 phrase)
Un monstre humain infiltré traque 2 à 4 survivants dans un manoir instable où les pièces changent dès qu'on les quitte du regard.

## Joueur cible
Amis jouant ensemble, rechercheurs d'horreur sociale, coopération et situations de tromperie imprévisibles.

## Boucle centrale (30 s – 3 min)
Rejoindre le lobby, identifier ou dissimuler le monstre, explorer le manoir, récupérer et installer les objets des trois missions, puis fuir avant la mort ou la fin du temps.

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
| Transformation | Transformation répétée | Durée limitée et recharge côté serveur |
| Attaque | Attaque hors portée | Distance, rôle, forme monstrueuse et cooldown validés |
| Regarder le monstre | Forcer des terrors | Regarde, direction, distance et Raycast validés |
| Missions | Faire avancer les objectifs sans item | Inventaire serveur et distance aux objets |
| Sortie | Fuir sans terminer | Mission finale obligatoire |

## Périmètre du prototype (quelques jours)
Une map, un monstre humain, cinq pièces modulaires, trois missions, interface temporaire et nouvelles manches automatiques.

## Métriques de décision et critère d'arrêt
| Métrique | Seuil pour continuer | Seuil d'arrêt |
|---|---|---|
| Rétention J1 | >= 25 % | < 10 % |
| Durée de session moyenne | >= 15 min | < 8 min |
| Conversion (achats / joueurs) | Sans monétisation | Sans monétisation |
