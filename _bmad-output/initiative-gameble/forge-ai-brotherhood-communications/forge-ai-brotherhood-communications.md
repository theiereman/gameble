# Idée forgée : communications quotidiennes de la Confrérie (issue #76)

**Décision centrale** : pas de modèle de langage à l'affichage pour les messages personnels. Une bibliothèque de gabarits écrite une fois par un modèle avancé (Fable), validée par l'auteur ; le serveur choisit et remplit.

## Verrouillé
- Voix : la Confrérie, entité d'entreprise satirique qui surveille les « agents ». Deux registres : DIRECTION (administratif froid) et FAMILLE (un employeur qui joue la famille ; le mot « famille » n'apparaît jamais, on écrit « Confrérie »). La Confrérie est ridicule, jamais le joueur.
- Ruby déduit une situation à partir de faits réels (Chattomètre, bonus quotidien, capsules, `last_seen_at`), choisit un gabarit non vu par ce joueur récemment et remplit les emplacements (`{capsules}`, `{serie}`, `{chattometre}`, `{rang}`, `{absence}`, `{carte}`, `{agent}`), déjà formatés avec unité et accord.
- Comparaisons : le rang réel du Chattomètre, plus des collègues fictifs (« Agent 4417 »). Un agent fictif n'est jamais « inconnu » ni « à confirmer ».
- Annonces globales : déclenchées par des événements du jeu, quelques-unes par jour, générées par modèle (Haiku, ou Fable pour quelques euros par mois), repli sur des textes écrits d'avance. Les messages du staff passent avant tout message généré.
- FR et EN écrits nativement, jamais traduits. Garde d'affichage : un même mécanisme n'est pas remontré au même joueur avant 7 jours.
- Règles de goût : `gouts-auteur.md` (une idée par message, compris à la première lecture, pas de promesse sur une vraie mécanique, une chute n'existe qu'une fois, pas de ton romantique).

## Rejeté
- Génération par Haiku à chaque message : répétition, sur-explication, ton bureaucratique, qualité imprévisible.
- Fable par joueur et par jour : coût non tenable à l'échelle.

## Reste à décider
- Seuil de joueurs actifs avant d'utiliser un agrégat réel.
- Emplacement : widget d'accueil mélangé aux annonces globales ou widget à part.
- Compléter le registre FAMILLE (5 à 8 gabarits par situation contre 7 à 12) avec des images neuves.
- Où vit la bibliothèque (i18n, limites de taille de fichier), puis découpage en tickets : communications du staff, annonces globales, personnalisation en dernier.

Livrables : `biblio-*.md` (264 gabarits, 176 retenus pour relecture), `pilote-*.md`, `bibliotheque-consignes.md`.
