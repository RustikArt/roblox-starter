# Journal des décisions

## ADR-0001 — Rojo + Git comme source de vérité
Le code et le contenu du jeu vivent dans des fichiers versionnés ; Studio est un client. Permet aux agents de travailler sur les fichiers, d'exécuter des vérifications automatiques et de construire le place en CI.

## ADR-0002 — Carte versionnée dans `world/`
La publication API remplace tout le place ; la carte doit être dans le repo pour que la CI ne l'écrase pas.

## ADR-0003 — Tests Lune pour la logique pure
La logique sans API Roblox est testée en ligne de commande, rapidement, par les agents.

## Modèle pour les suivantes
`ADR-000X — Titre` · Contexte · Décision · Conséquences · Alternatives écartées.

## ADR-0004 — Prototype sans persistance
Contexte : le premier jeu doit valider le gameplay plutôt que l'économie permanente.
Décision : aucune progression ou donnée joueur n'est persistée; toutes les variables sont remises à zéro à chaque manche.
Conséquences : moins de travail d'intégration, mais les joueurs perdent leur progression au serveur.
Alternatives écartées : DataStore brut et fournisseur ProfileStore avant validation du gameplay.

## ADR-0005 — ProximityPrompt et progression autoritaire côté serveur
Contexte : l'ancien aller-retour client-serveur pour choisir une cible d'interaction multipliait les intentions réseau et exposait des validations redondantes.
Décision : les objets de mission et portes possèdent des `ProximityPrompt` créés/traités par le serveur. Le serveur valide rôle, manche, état de vie, distance, visibilité, fréquence et progression; l'inventaire de mission est partagé et n'est jamais fourni par le client.
Conséquences : moins de remotes d'interaction et une seule source d'autorité; les tests Lune couvrent les règles pures, tandis que le fonctionnement des prompts doit être confirmé dans Studio.
Alternatives écartées : laisser le client choisir la cible ou annoncer la réussite d'une interaction.

## ADR-0006 — Roblox Input Action System
Contexte : les contrôles doivent couvrir clavier, manette et tactile sans maintenir plusieurs chemins d'entrée pour les mêmes actions.
Décision : décrire Sprint, Transform et Attack dans `src/Inputs.model.json`, les gérer par Input Action System et associer les bindings tactiles à de petits boutons HUD.
Conséquences : Workspace doit avoir `PlayerScriptsUseInputActionSystem` activé dans Studio; le contexte est utilisé directement depuis ReplicatedStorage, et le LocalScript client conserve un RunContext legacy afin de ne pas s'exécuter à la fois dans StarterPlayerScripts et dans le PlayerScripts cloné. Le comportement des contrôles reste à vérifier en playtest sur chaque plateforme.
Alternatives écartées : conserver une implémentation d'input distincte par périphérique.

## ADR-0007 — Profil Rojo vierge par défaut
Contexte : connecter Rojo à un nouveau place créait le dossier `Workspace.Map` et chargeait tous les systèmes du jeu Manor, alors qu'un place Baseplate/Spawn doit pouvoir rester vierge.
Décision : `default.project.json` ne mappe que le DataModel vide. Le jeu Manor reste accessible explicitement via `manor.project.json`; la validation construit les deux profils, et la publication continue d'utiliser le build Manor.
Conséquences : `rojo serve` ne crée pas `Workspace.Map`; la Baseplate et le SpawnLocation proviennent du modèle Studio et ne sont pas remplacés par Rojo.
Alternatives écartées : supprimer définitivement le jeu Manor ou continuer à en faire le profil par défaut.

## ADR-0008 — Boucle maison puis cave modulaire
Contexte : le premier prototype doit ouvrir sur une préparation rassurante, puis déplacer le groupe vers une cave changeante et silencieuse.
Décision : remplacer la progression fusibles/cartes/modules par trois objets à ranger dans un carton, puis un artefact et trois objets à récupérer dans la cave. `MapService` assemble six modules à partir d'un layout seedé à chaque manche et choisit trois destinations de téléportation côté serveur.
Conséquences : la maison reste Rojo; la cave et ses spawns sont générés au runtime. Les règles pures de mission et de layout sont testées avec Lune. Le regard tue après une exposition prolongée; l'attaque au contact reste disponible.
Alternatives écartées : génération d'une carte entièrement libre, carte fixe ou élimination instantanée dès le premier regard.

## ADR-0009 — Musique de préparation et cave silencieuse
Contexte : la phase maison doit sembler rassurante, sans prolonger l'introduction ni conserver de musique dans la cave.
Décision : jouer une seule fois, sans boucle, le morceau gratuit « Calm Piano » d'APMOfficial (Creator Store, asset `131817922875788`) pendant la préparation. Arrêter la lecture au passage en cave.
Conséquences : aucun paquet ou outil supplémentaire; l'audio est référencé par son asset id dans `Config.luau`.
Alternatives écartées : ajouter une dépendance musicale ou maintenir une piste pendant l'exploration de la cave.
