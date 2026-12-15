<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Feuille de route d'Emporium

Mise à jour le 15 déc. 2026, après la fusion des lots 7 à 12 dans `Main`.
Le périmètre de la V1 reprend les choix du propriétaire du 13 et du 15 déc.
Ce qui n'est pas écrit ici n'est pas décidé.

**Où on en est.** Les lots 7 à 12 sont dans `Main` (« Lot 7 à 12 (#2) »,
15 déc.). Le propriétaire est peu disponible jusqu'au week-end du
19 déc. : les lots continuent en sessions autonomes, d'abord le lot
qualité, puis le lot 13 ; chaque fusion se fait dès que possible. Les sessions
partent de `Main`.

## Fait et vu par le propriétaire

Recettes des 12 et 15 déc. dans une VM Mageia 10 neuve (Plasma).

- À propos : « Emporium 0.11.0 », « Basé sur KDE Discover 6.5.6 ». Icône
  qui remplit son cadre.
- Page Sources en langage simple, avec « Paramètres avancés » : un seul mot
  de passe pour les quatre dépôts non libres ; Flathub en un seul
  interrupteur, qui suit aussi les changements faits dans un terminal.
- Explorer : catégories en haut ; les cartes de la sélection ont leur nom
  et leur icône.
- Flatpak : « Pour moi seulement » (sans mot de passe) ou « Pour tout
  l'ordinateur » ; ajout d'une source Flatpak par adresse ou par fichier.
- Une seule fiche pour une appli installée en RPM et présente sur Flathub
  (KColorChooser), avec le choix de la source.
- D5 (question avant une suppression) et D6 (en-tête compact).
- Mot de passe : option 3 de `docs/POLKIT.md` retenue (autorisation gardée
  1 heure).

## V1 : ce qui reste

### Lot qualité (avant le lot 13)

**État au 15 déc.** : fait dans la demande de fusion 13 (« Lot qualité : CI
obligatoire, recette automatique, sanitizers »), à fusionner par le
propriétaire. Détail et preuves : `docs/internal/STATE.md`, « Quality lot
(15 Dec.) ». Reste au propriétaire : rendre le contrôle « test »
obligatoire dans le ruleset de `Main`, puis faire une fois la recette
manuelle de version proposée dans `STATE.md` (elle entrera ensuite dans
`docs/TESTING.md`).

But : qu'un changement ne puisse plus casser l'existant sans que la CI le
dise, et réduire la recette manuelle à un contrôle court par version.
Choix du propriétaire, 15 déc.

1. CI sur chaque demande de fusion : la CI de la PR 8 (lint, puis
   `tools/check.sh` dans `mageia:10`), reprise dans ce lot. Le contrôle
   « test » devient obligatoire dans le ruleset de `Main`.
2. Recette automatique : les scénarios de `tools/tests/real` tournent dans
   la CI, avec le vrai PackageKit et un polkit qui journalise chaque
   demande. Chaque point automatisable des recettes des 12 et 15 déc. a son
   scénario.
3. Règle de non-régression dans `CLAUDE.md` : un défaut trouvé en recette
   devient d'abord un test qui échoue, puis il est corrigé.
4. Au-dessus du standard, sur les seuls fichiers d'Emporium : détecteurs
   d'erreurs mémoire (ASan, UBSan) pendant les tests, analyse statique
   (clang-tidy) bloquante, couverture de code qui ne peut pas baisser.
5. Captures : la CI produit un rapport avant/après des captures.
6. Recette manuelle de version : la liste courte de ce qu'une CI ne peut
   pas voir (vraie fenêtre de mot de passe, rendu sur un vrai écran), dans
   `docs/TESTING.md`.

### Lot 13 : corrections de la recette du 15 déc.

Le propriétaire trie ces points avant la session. Chaque défaut devient
d'abord un test qui échoue (règle du lot qualité).

1. Annuler pendant la demande de mot de passe : la fenêtre reste ouverte,
   puis PackageKit plante. C'est un bogue de PackageKit 1.3.5, corrigé en
   amont sur la branche main seulement (commits `ff2772ab` et `457dbf6a`).
   Pour Emporium : griser Annuler pendant l'attente du mot de passe.
2. Mises à jour RPM : « Tâche (0 %) » reste à 0 % et la barre est pleine
   du début à la fin (dnf5 ne donne pas de pourcentage). Quand le
   pourcentage est inconnu : barre indéterminée, texte sans pourcentage.
3. Firefox (RPM sans métadonnées) : deux fiches, Flathub et Mageia, et rien
   dans la recherche ne dit qu'il est installé. Il faut une seule fiche,
   avec le choix de la source et la mention « installé », comme pour
   KColorChooser. Règle : ne jamais dupliquer les fiches.
4. Question « Où installer » : toujours présélectionner « Pour moi
   seulement (recommandé) », quel que soit le choix précédent.
5. Bandeau « réglages et données » d'un Flatpak supprimé : le placer juste
   sous la bannière, avant Version et Licence.
6. Page Sources : « Ajouter une source… » dans la page simple ; retirer
   « Voir les applications » de la ligne Flathub.
7. Recherche : résultats en tuiles, ou lignes qui ne s'étirent pas
   jusqu'au bord de la fenêtre.
8. Vus dans les captures et le journal : icône générique de KColorChooser
   côté Mageia ; logo de Flathub lu comme un chemin local ; filtre
   `*.flatpakrepo` introuvable dans le sélecteur de fichier ; boucles de
   liaison QML (AddonsView, CarouselInlineView, SoukApplicationPage.qml).

Avec ce lot : mettre en œuvre l'option 3 du mot de passe (réglage par
machine, pas livré par défaut : dire comment le proposer), et confirmer D4
(fenêtre maximisée conservée).

### Lot 14 : finitions

- Page Mises à jour : contenu centré, colonne de version, badge RPM ou
  Flatpak.
- Page Installé : contenu centré, bascule Liste ou Tuiles.
- Fiche d'une appli : bannière qui ressort, logo centré, bouton
  d'installation en bas à gauche, texte sous les captures mis en forme.
- Page Raccourcis clavier plus soignée.
- Description en français quand l'éditeur n'en fournit pas (Firefox) :
  reprendre le commentaire traduit du fichier `.desktop` installé, ou une
  petite table de résumés pour les applis de la sélection.

### Dépôt et publication

- Hygiène du dépôt : en-têtes SPDX au nom de VertOurs dans tous les
  fichiers d'Emporium.
- README fini, avec de vraies captures prises dans la VM, avant la
  publication de la V1.
- Préfixe privé `/usr/lib64/emporium` et paquet RPM installable à côté de
  plasma-discover.

## Après la V1

- Nouveau logo, lisible en petit et simple.
- Robot de suivi de KDE (GitHub Actions) : à chaque nouvelle version de
  Discover, il tente la fusion, lance les tests et ouvre une demande de
  fusion, ou un ticket en cas de conflit.
- Correctifs génériques proposés à KDE (fenêtre maximisée, barre Flatpak,
  fusion des doublons).

## V2

- Panier : en dernier, ou proposé à KDE.
- Fenêtre d'accueil pour les débutants (Flatpak ou RPM), case « ne plus
  afficher », réactivable dans les Préférences.
- Réglages dnf dans les Préférences, après vérification que PackageKit les
  respecte.
- Explorer : bandeaux par catégorie à partir des listes de Flathub
  (populaires, tendances).

## Plus tard

- Permissions Flatpak expliquées : flatpak-kcm, réglages proposés par la
  communauté, profils « verrouillé » et « pratique ».
- Notifications de mises à jour cohérentes avec Emporium (piste :
  DiscoverNotifier).
- Interface pour défaire le réglage de l'option 3 du mot de passe.
- Plan B d'hébergement si GitHub Actions devient payant.

## Retiré (choix du propriétaire, 13 déc.)

- Multi-distribution : trop gros. Ce qui est propre à Mageia reste isolé
  dans le code.
- « Sélection Mageia » et bannière d'Explorer : trop de travail éditorial.
  Si un jour, avec un contenu automatique venu de Flathub.
