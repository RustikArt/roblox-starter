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

## Prototype The Last Parcel
- `RoundService` orchestre Waiting, Countdown, Preparing (maison), Playing (cave) et Ended, attribue secrètement le monstre et fait passer le groupe de la maison à la cave lorsque le carton est rempli.
- `MapService` assemble six modules rocheux à partir d'une disposition déterministe pour chaque seed de manche; il déplace les spawns, l'issue et trois destinations de téléportation sélectionnées côté serveur.
- `MapRules` porte le choix pur des layouts, permutations et destinations; ses invariants sont testés par Lune.
- `MonsterService` valide sprint, attaque au contact, terreur causée par le regard et téléportation. Les remotes n'acceptent ni position ni cible de téléportation arbitraires.
- `MissionService` crée les objets et ProximityPrompts côté serveur; `MissionRules` porte la collecte maison, le carton et les prérequis de la cave en logique pure.
- `DoorService` vérifie côté serveur rôle, manche, distance, visibilité et fréquence pour les portes Rojo.
- `MapReferences` choisit les dossiers `Lobby` et `Manor` contenant les marqueurs attendus du contenu Rojo, afin que d'anciens dossiers homonymes ne bloquent pas le démarrage.
- `Network.luau` centralise les RemoteEvents; le client ne transmet que des intentions, jamais les résultats ni les identités.
- `Inputs.model.json` décrit les actions Roblox Input Action System dans `ReplicatedStorage.Inputs`; le client utilise ce contexte partagé sans le cloner, notamment pour ouvrir la carte du monstre.

La maison et le lobby sont contenus dans `world/Map.model.json`; la cave est assemblée par `MapService` au runtime. `emitLegacyScripts` garde le client en LocalScript dans `StarterPlayerScripts`, évitant l'exécution double d'un Script client non legacy dans un conteneur template. Les contrôles IAS doivent aussi être activés dans les propriétés Workspace du projet Studio avant validation en jeu. Le test Lune/build ne remplace pas un playtest réel multijoueur.
