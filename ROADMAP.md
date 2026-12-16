<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Feuille de route d'Emporium

Mise à jour le 15 déc. 2026, après la fusion des lots 7 à 12 dans `Main`.
Le périmètre de la V1 reprend les choix du propriétaire du 13 et du 15 déc.
Ce qui n'est pas écrit ici n'est pas décidé.

**Où on en est.** Les lots 7 à 12 sont dans `Main` (« Lot 7 à 12 (#2) »,
15 déc.), ainsi que le lot qualité. Le lot 13 (corrections de la recette du
15 déc.) est fait sur la branche `claude/lot13-recette`, dans la demande de
fusion 15, à relire et à fusionner par le propriétaire : voir « Lot 13 »
plus bas. Le propriétaire est peu disponible jusqu'au week-end du
19 déc. : les lots continuent en sessions autonomes ; chaque fusion se fait
dès que possible. Les sessions partent de `Main`.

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

**État au 15 déc. au soir : fait, en attente de relecture.** Branche
`claude/lot13-recette`, demande de fusion 15 (« fix: correct the defects
found in the 15 Dec. acceptance test (lot 13) »). Chaque défaut a d'abord
eu son test qui échoue. Le détail, avec les commandes qui prouvent, est dans
`docs/internal/STATE.md` (« Lot 13 ») ; ce que seul le propriétaire peut
vérifier est dans « Lot 13 acceptance test » du même fichier.

1. Annuler pendant la demande de mot de passe : **fait.** Annuler est grisé
   tant que polkit est interrogé (on annule dans la fenêtre du mot de
   passe), pour une application et sur la page Mises à jour. Le plantage de
   PackageKit a été reproduit dans le conteneur, sans Emporium.
2. Mises à jour RPM, « Tâches (0 %) » : **fait.** Tant que PackageKit ne
   donne pas de pourcentage, le texte dit « Tâches » et la barre bouge sans
   valeur. La barre « pleine » de la recette est le dessin de Breeze pour
   une barre sans valeur (toute la largeur, rayures qui bougent) : gardé
   tel quel, à juger sur un vrai écran.
3. Firefox en deux fiches : **fait, avec une limite.** Avec Flathub ajouté,
   le paquet de Mageia prend la description du catalogue de Flathub : une
   seule fiche, marquée installée, avec le choix de la source, Supprimer et
   Lancer. Limite : après l'ajout de Flathub, il faut relancer Emporium.
   Sans Flathub, Firefox reste un paquet sans description.
4. Question « Où installer » : **fait.** « Pour moi seulement
   (recommandé) » est toujours présélectionné.
5. Bandeau « réglages et données » : **fait.** Il est sous la bannière de
   la fiche, avant Version et Licence, comme les autres messages d'une
   source.
6. Page Sources : **fait.** « Ajouter une source… » est dans la carte
   Flatpak de la page simple ; « Voir les applications » n'est plus sur la
   ligne Flathub.
7. Recherche : **fait.** Choix le plus petit : on garde des lignes, larges
   de 50 unités de grille au plus et centrées (recherche et liste d'une
   catégorie). Les tuiles se décideront avec la page Installé, au lot 14.
8. Icône de KColorChooser côté Mageia : **fait.** Quand les métadonnées
   n'ont pas d'icône, celle que nomme le fichier `.desktop` installé.
9. Journal : logo de Flathub lu comme un chemin local, **fait** ; boucle de
   liaison de `SoukApplicationPage.qml`, **fait** (reproduite, puis
   corrigée) ; filtre `*.flatpakrepo`, **rien à corriger** (le filtre est
   juste : tout sélecteur de fichier de Qt Quick affiche ce message avec le
   sélecteur de KDE) ; boucles d'AddonsView et de CarouselInlineView, **non
   corrigées** (fichiers de KDE inchangés).
10. Mot de passe, option 3 : **écrit.** `docs/POLKIT.md` dit comment garder
    l'autorisation une heure sur une machine, le vérifier et revenir en
    arrière. Rien n'est installé. Pour le paquet de la V1, proposition d'un
    sous-paquet optionnel dans `docs/internal/STATE.md` : à décider.

Reste au propriétaire : la recette du lot 13 (une dizaine de gestes), dont
la confirmation de D4 (fenêtre maximisée conservée), jamais vérifiée sur
une vraie machine ; puis la fusion.

### Lot 14 : finitions

- Page Mises à jour : contenu centré, colonne de version, badge RPM ou
  Flatpak.
- Page Mises à jour, défaut trouvé à la fin du lot 13 et non corrigé : elle
  peut dire « À jour » alors qu'une mise à jour est connue, quand on
  l'ouvre pendant que la logithèque charge encore ses applications (vu
  dans le conteneur et dans la CI ; `docs/internal/STATE.md`, lot 13,
  point 2). « Rafraîchir » (F5) fait alors apparaître la mise à jour. À
  reproduire d'abord par un test, puis à corriger.
- Firefox en une seule fiche sans relancer Emporium après l'ajout de
  Flathub (limite du lot 13, point 3).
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
