# Architecture

## Couches
- `shared` : config et logique pure (testable avec Lune), aucune dépendance serveur/client.
- `server` : services démarrés par `Main.server.luau` dans un ordre explicite. Autorité sur les données et l'économie.
- `client` : UI, input, rendu. Demande, n'impose jamais.

## Conventions
- Un module = une responsabilité. `--!strict` partout.
- Services serveur : table avec une fonction `start()`.
- Réseau : tout RemoteEvent/RemoteFunction est déclaré à un endroit unique, ses arguments sont validés par `RemoteGuard` côté serveur.
- Données joueur : persistance via une bibliothèque éprouvée (à choisir, voir DECISIONS.md), jamais de DataStore brut dispersé.

## Évolution
Ajoute ici chaque système important (diagramme ou liste) quand il est créé.

## Profils Rojo
- `default.project.json` est le profil vierge : il ne mappe aucun contenu sous `Workspace`, donc il ne crée pas `Workspace.Map`. Une place Studio créée avec le modèle Baseplate conserve sa Baseplate et son SpawnLocation, qui restent hors du mapping Rojo.
- `manor.project.json` est le profil explicite du jeu Manor et mappe `world/Map.model.json` ainsi que les scripts de jeu.

## Prototype Manifeste de Whispers
- `RoundService` orchestre Waiting, Countdown, Preparing, Playing et Ended, attribue un monstre sans révéler les rôles aux autres joueurs, place jusqu'à cinq participants et vérifie les conditions de manche.
- `MonsterService` valide transformation, sprint, attaque au contact et terreur via rôle, état, fréquence, direction, distance et Raycast.
- `RoomService` transforme une pièce à la fois après une période sans observation directe ni joueur proche.
- `MissionService` gère les objets et ProximityPrompts créés côté serveur; `MissionRules` porte l'inventaire partagé et l'ordre des objectifs en logique pure testée avec Lune.
- `DoorService` ajoute des portes ouvrables à la géométrie Rojo et vérifie côté serveur rôle, manche, distance, visibilité et fréquence.
- `MapReferences` choisit les dossiers `Lobby` et `Manor` contenant les marqueurs attendus du contenu Rojo, afin que d'anciens dossiers homonymes ne bloquent pas le démarrage.
- `Network.luau` centralise les RemoteEvents; le client ne transmet que des intentions, jamais les résultats ni les identités.
- `Inputs.model.json` décrit les actions Roblox Input Action System dans `ReplicatedStorage.Inputs`; le client utilise ce contexte partagé sans le cloner.

La carte est contenue dans `world/Map.model.json`; `emitLegacyScripts` garde le client en LocalScript dans `StarterPlayerScripts`, évitant l'exécution double d'un Script client non legacy dans un conteneur template. Les contrôles IAS doivent aussi être activés dans les propriétés Workspace du projet Studio avant validation en jeu. Le test Lune/build ne remplace pas un playtest réel multijoueur.
