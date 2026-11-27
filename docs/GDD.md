# Game Design Document

> Ce GDD décrit le profil optionnel `manor.project.json`. Le profil Rojo par défaut est vierge.

## Pitch
Un groupe d'amis prépare une livraison dans une maison chaleureuse, puis descend dans une cave qui change de forme où un monstre contrôlé par un joueur les traque.

## Joueurs et manche
- 3 à 5 joueurs par manche; le serveur choisit secrètement un monstre.
- Les survivants apparaissent dans le lobby, puis dans la maison. Le monstre est déjà plus grand qu'eux.
- La phase maison est courte et sûre : musique douce, lumière chaude, collecte de trois objets et rangement dans le carton.
- Quand le carton est prêt, tout le groupe est déplacé dans la cave. La musique s'arrête; l'éclairage devient froid et désaturé.
- Dans la cave, récupérer l'objet principal et trois objets, puis rejoindre la sortie.
- Les manches s'achèvent quand les survivants sont éliminés, se sont échappés ou que le temps est écoulé.

## Boucle centrale
Préparer le carton ensemble → explorer une cave modulaire immense → éviter le regard et les attaques du monstre → récupérer les objectifs → s'échapper.

Le monstre est incarné par le joueur tiré au sort. Fixer directement son visage augmente rapidement la terreur; une exposition prolongée peut tuer. Le monstre peut aussi attaquer au contact et se téléporter entre trois repères sélectionnés aléatoirement parmi les modules de la cave via sa carte.

## Contrôles
- Clavier/souris : Maj pour sprinter, M pour ouvrir la carte du monstre, clic gauche pour attaquer.
- Manette : clic stick pour sprinter, gâchette droite pour attaquer.
- Tactile : boutons d'action HUD; la carte du monstre s'ouvre via le bouton CARTE.
- Les interactions de mission utilisent `ProximityPrompt`.

## Carte et ambiance
- Le lobby conserve son point de spawn.
- La maison est un ensemble compact de pièces low-poly à lumière chaude.
- La cave est construite à partir de six modules géométriques. Leur agencement et leur permutation changent à chaque manche; objets, spawns et destinations du monstre sont également redistribués.
- Les modules de cave utilisent roches, dalles et plafonds sombres; aucune musique n'y joue.
- La musique de préparation utilise le morceau gratuit « Calm Piano » de APMOfficial (Creator Store, asset `131817922875788`); la lecture ne boucle pas et s'arrête à la transition vers la cave.
- Le monstre conserve une silhouette humanoïde, agrandie et déformée par des yeux asymétriques lumineux générés en jeu, sans modèle externe.

## Progression et économie
Aucune monnaie, sauvegarde ou progression permanente. La progression se réinitialise à chaque manche.

## Risques d'exploit
| Système | Exploit possible | Parade serveur |
|---|---|---|
| Menace du regard | Envoyer une direction caméra falsifiée ou regarder à travers les murs | Direction finie et cohérente, distance, cône de vision et Raycast serveur |
| Attaque | Toucher à distance ou à travers un obstacle | Rôle, état, portée, cooldown, direction et ligne de vue vérifiés |
| Téléportation | Choisir une destination arbitraire ou téléporter hors manche | Le client ne transmet qu'un index borné; rôle, vie, phase, destinations et recharge validés côté serveur |
| Missions | Collecter en boucle ou sauter l'étape maison | Objets consommés, compteur partagé et ordre des objectifs autoritaires |
| Interactions | Utiliser un prompt hors portée ou à travers un mur | Rôle, état, distance, visibilité et fréquence validés côté serveur |

## Périmètre du prototype
Une maison, un lobby/spawn, une cave modulaire, un monstre joueur contre deux à quatre survivants, missions du carton et de la cave, carte de téléportation du monstre, HUD clavier/tactile et manches automatiques. Les layouts sont générés avec des pièces simples; les contrôles manette, la lisibilité et l'équilibrage restent à valider en playtest multijoueur.

## Critères de validation
- Le groupe comprend l'étape du carton et le changement d'ambiance sans instruction externe.
- Les survivants peuvent terminer la mission de cave tout en évitant le monstre.
- Les layouts de cave, spawns et destinations diffèrent entre manches.
- Vérifier la rétention J1 et la durée de manche avant d'ajouter de la progression permanente ou de la monétisation.
