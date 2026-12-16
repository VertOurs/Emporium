<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Feuille de route d'Emporium

Mise à jour le 16 déc. 2026, après la fusion du lot 13 dans `Main` et la
fin du lot 14. Le périmètre de la V1 reprend les choix du propriétaire du
13, du 15 et du 16 déc. Ce qui n'est pas écrit ici n'est pas décidé.

**Où on en est.** Les lots 7 à 13 et le lot qualité sont dans `Main` (le
lot 13 par la demande de fusion 15, le 16 déc.). Le lot 14 (défauts de la
recette du 16 déc., puis finitions) est fait sur la branche
`claude/lot14-finitions`, dans la demande de fusion 16, à relire et à
fusionner par le propriétaire : voir « Lot 14 » plus bas. Les sessions
partent de `Main`.

**Visibilité du projet (choix du propriétaire, 15 déc., repris dans la
consigne du lot 14).** Le projet n'est
rendu visible (testeurs, annonces) qu'à la fin de la V2. Pas de bêta
publique après la V1.

## Fait et vu par le propriétaire

Recettes des 12, 15 et 16 déc. dans une VM Mageia 10 neuve (Plasma).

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
  1 heure), appliquée et vérifiée dans la VM le 16 déc.
- Recette du 16 déc. (lot 13) : Annuler grisé pendant le mot de passe,
  Firefox en une seule fiche, « Pour moi seulement » présélectionné,
  bandeau « réglages et données » sous la bannière, lignes de la recherche
  centrées, icône de KColorChooser, fenêtre maximisée conservée (D4).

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

**Fait et fusionné le 16 déc.** (demande de fusion 15, « fix: correct the
defects found in the 15 Dec. acceptance test (lot 13) »). Le détail est dans
`docs/internal/STATE.md` (« Lot 13 »).

Recette du propriétaire, le 16 déc., dans la VM Mageia 10 (Plasma) :

- Bons : points 1, 3, 4, 5, 7, 8 et 10, et D4 (la fenêtre reste
  maximisée). Point 10 : l'autorisation est gardée une heure
  (`pkcheck --list-temp`), une seconde installation 6 minutes plus tard ne
  demande pas de mot de passe.
- Point 1, page Mises à jour : sans objet, « Tout mettre à jour » ne
  demande jamais de mot de passe.
- Point 2 : le texte « Tâches » sans pourcentage n'a pas été observé, et
  la barre sans valeur a toujours l'air pleine. Repris au lot 14, point 4.
- Point 6 : défaut. La source ajoutée depuis la page simple n'apparaît
  dans la liste qu'après une relance. Repris au lot 14, point 1.
- Point 9 : plus de boucle de liaison ; défaut : 24 lignes « qt.svg:
  Cannot open file » pour le logo de Flathub sur le bouton de la source.
  Repris au lot 14, point 2.
- Trouvé en plus : Solarus Launcher, Solitaire (Aisleriot) et 0 A.D.
  proposent Mageia d'abord alors qu'ils existent aussi en Flatpak. Repris
  au lot 14, point 3.

### Lot 14 : défauts de la recette du 16 déc., puis finitions

**État au 16 déc. au soir : fait, en attente de relecture.** Branche
`claude/lot14-finitions`, demande de fusion 16 (« fix: correct the defects
of the 16 Dec. acceptance test and finish the pages (lot 14) »). Chaque
point a d'abord eu son test qui échoue. Le détail, avec les commandes qui
prouvent, est dans `docs/internal/STATE.md` (« Lot 14 ») ; ce que seul le
propriétaire peut vérifier est dans « Lot 14 acceptance test » du même
fichier.

Défauts :

1. Source ajoutée depuis la page simple : **fait, à confirmer dans la VM.**
   Le défaut n'a pas été reproduit dans le conteneur (la source arrive dans
   la liste 1 à 3 secondes après « Ajouter », une fois son catalogue
   téléchargé). Pendant cette attente, la page affiche maintenant une ligne
   « Ajout de … » avec un indicateur d'activité, sur la page simple et dans
   les paramètres avancés.
2. Logo de Flathub sur le bouton de la source : **fait.** Le bouton prend
   une icône du thème ; plus aucune ligne « qt.svg: Cannot open file ».
3. « Flatpak d'abord » inégal : **fait.** Cause : un code lu de travers dans
   les métadonnées AppStream (les noms sous lesquels une appli est aussi
   connue). Solarus Launcher, Aisleriot et 0 A.D. suivent maintenant la
   règle, comme 55 applications liées seulement par ces noms.
4. Progression sans pourcentage : **fait.** Tant qu'aucun pourcentage n'est
   connu : le texte « Tâches », un indicateur d'activité, pas de barre.
   Ensuite « Tâches (n %) » et la barre.
5. Page Mises à jour qui disait « À jour » : **fait.** La page relit la
   liste quand la logithèque annonce des mises à jour ; le scénario exige
   zéro appui sur « Rafraîchir ».
6. Firefox en une seule fiche sans relancer Emporium après l'ajout de
   Flathub : **fait.**

Finitions :

7. Page Mises à jour : **fait.** Lignes centrées (50 unités de grille au
   plus), colonne des versions, badge RPM ou Flatpak ; en fenêtre étroite,
   les versions passent sous le nom.
8. Page Installé : **fait.** Contenu centré, bascule « Liste » ou
   « Tuiles » gardée d'une session à l'autre ; tuiles dans le style des
   cartes d'Explorer, avec le badge de la source et le bouton Supprimer.
9. Fiche d'une appli : **fait.** Bannière teintée à la couleur de l'icône,
   logo centré, bouton d'installation en bas à gauche, description mise en
   forme.
10. Page Raccourcis clavier : **fait.** Une page dans le style des
    Préférences, par groupes, touches dessinées ; l'entrée du menu et
    Ctrl+Alt+, sont gardées ; Ctrl+Q, jamais listé, a été ajouté.
11. Description en français : **fait, avec une limite.** Ce n'était pas une
    erreur de choix de langue : Firefox n'a pas de description française
    (ni chez Flathub, ni chez Mageia). Pour une appli installée dont la
    description est en anglais, la fiche affiche en tête le commentaire
    traduit de son fichier `.desktop` (« Navigue sur Internet »), et le
    texte de l'éditeur reste dessous. Rien n'est traduit par Emporium.
    Limite : rien pour une appli qui n'est pas installée ; la table de
    résumés pour la sélection n'a pas été faite.

Reste au propriétaire : la recette du lot 14 (ce qu'une CI ne voit pas :
le rendu des pages 7 à 10 sur un vrai écran, la source ajoutée depuis la
page simple, le bouton de la source, le texte « Tâches » pendant une vraie
mise à jour) ; puis la fusion.

### Dépôt et publication

- Hygiène du dépôt : en-têtes SPDX au nom de VertOurs dans tous les
  fichiers d'Emporium.
- README fini, avec de vraies captures prises dans la VM, avant la
  publication de la V1.
- Préfixe privé `/usr/lib64/emporium` et paquet RPM installable à côté de
  plasma-discover.

## Après la V1

- Correctifs génériques proposés à KDE (fenêtre maximisée, barre Flatpak,
  fusion des doublons).

## V2

Contenu fixé par le propriétaire le 16 déc. Le projet est rendu visible à
la fin de cette version.

- Fenêtre d'accueil pour les débutants (Flatpak ou RPM), case « ne plus
  afficher », réactivable dans les Préférences.
- Réglages dnf dans les Préférences, après vérification que PackageKit les
  respecte.
- Explorer par catégories : bandeaux par catégorie à partir des listes de
  Flathub (populaires, tendances).
- Panier.
- Permissions Flatpak expliquées : flatpak-kcm, réglages proposés par la
  communauté, profils « verrouillé » et « pratique ».
- Nouveau logo, lisible en petit et simple.
- Robot de suivi de KDE (GitHub Actions) : à chaque nouvelle version de
  Discover, il tente la fusion, lance les tests et ouvre une demande de
  fusion, ou un ticket en cas de conflit.

Idées du 16 déc. pour la V2 (à préciser) :

- Un « Paramètres avancés » par bloc (Flatpak, RPM…) au lieu d'une seule
  page, lente à s'ouvrir.
- « Voir les applications » d'une source : seulement dans les paramètres
  avancés.
- Page Installé : tri par « installé par l'utilisateur » et par ordre
  d'installation.

## Plus tard

- Notifications de mises à jour cohérentes avec Emporium (piste :
  DiscoverNotifier).
- Interface pour défaire le réglage de l'option 3 du mot de passe.
- Plan B d'hébergement si GitHub Actions devient payant.

## Retiré (choix du propriétaire, 13 déc.)

- Multi-distribution : trop gros. Ce qui est propre à Mageia reste isolé
  dans le code.
- « Sélection Mageia » et bannière d'Explorer : trop de travail éditorial.
  Si un jour, avec un contenu automatique venu de Flathub.
