<!--
SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
SPDX-License-Identifier: CC0-1.0
-->

# Feuille de route d'Emporium

**Proposition, à valider par le propriétaire.** Écrite le 11 déc. 2026, à la
fin du lot 11. Rien ici n'est décidé tant que le propriétaire ne l'a pas dit.

Légende : **[fait, à tester]** = codé dans la nuit du 11 déc., puis vérifié
le 11 déc. au matin dans un conteneur `mageia:10` avec le vrai PackageKit
(dnf5), le vrai Flathub et fwupd (voir `docs/internal/STATE.md`, « Checks in
mageia:10 ») ; il reste à le voir sur la vraie machine. **[à décider]** =
attend un choix du propriétaire ; sans mention = à faire.

## V1 : la ligne d'arrivée

Bogues

- Mot de passe demandé trop souvent. **[à décider]** Le diagnostic et les
  options sont dans `docs/POLKIT.md`, deux fichiers sont prêts dans
  `packaging/polkit/` (non installés). Côté Emporium, les dépôts d'un groupe
  sont changés l'un après l'autre pour ne demander qu'une fois **[fait, à
  tester]** : dans `mageia:10`, un clic fait 4 demandes à polkit pour la
  même action et le même processus, donc une seule fenêtre attendue ; la
  fenêtre elle-même reste à compter sur la vraie machine.
- Fiche qui ignore le RPM installé (Firefox). **[fait, à tester]** La fiche
  dit « Firefox est déjà installé depuis Mageia (paquet firefox) » et mène à
  la version installée ; quand la source installée a ses propres
  métadonnées, c'est elle qui s'affiche d'abord. Reste : la page Installé ne
  liste toujours pas un RPM sans métadonnées AppStream.
- Description dans la langue du système. Diagnostic fait : Emporium choisit
  bien le français quand il existe ; Mozilla ne fournit pas de description
  française pour Firefox (vérifié dans le catalogue de Flathub du 11 déc. :
  aucune traduction pour `org.mozilla.firefox`). Pistes : reprendre le commentaire traduit du
  fichier `.desktop` installé, ou une petite table de résumés français pour
  les applis de la sélection.

Confirmer sur la vraie machine

- D1 (progression pendant une mise à jour RPM), D4 (fenêtre maximisée
  conservée), D5 (question avant suppression), D6 (en-tête compact).

Finitions

- À propos : version 0.11.0, auteur, crédits. **[fait, à tester]**
- Icône : dessin plein cadre, sans bulles **[fait, à tester]**, puis nouveau
  logo.
- Page Sources en langage simple, avec « Paramètres avancés ». **[fait, à
  tester]**
- Page Mises à jour : contenu centré, colonne de version, badge RPM ou
  Flatpak.
- Page Installé : contenu centré, bascule Liste ou Tuiles.
- Fiche d'une appli : bannière harmonieuse qui ressort, logo centré, bouton
  d'installation en bas à gauche, texte sous les captures mis en forme.
- Page Raccourcis clavier plus soignée.

Intégration

- Fusion des lots 7 à 11 dans `Main` (deux demandes de fusion ouvertes :
  « Lots 7 à 10 », puis « Lot 11 »).
- Préfixe privé `/usr/lib64/emporium` et paquet RPM installable à côté de
  plasma-discover.
- Robot de suivi de KDE (GitHub Actions) et règle « pas de logique nouvelle
  dans les fichiers KDE de libdiscover » (la règle est dans `CLAUDE.md`
  depuis le lot 11).

## V2

- Panier : « Ajouter au panier », onglet Panier ou En cours qui montre ce
  qui va s'installer et comment, puis tout lancer d'un coup.
- Fenêtre d'accueil pour les débutants (Flatpak ou RPM), case « ne plus
  afficher », réactivable dans les Préférences.
- Réglages dnf dans les Préférences (fastestmirror, téléchargements
  parallèles…), après vérification que PackageKit les respecte.
- Multi-distribution (par exemple Kubuntu, avec les sources de la
  distribution hôte). La page Sources liste déjà telles quelles les sources
  d'une distribution inconnue (vu sur Ubuntu 26.04 cette nuit).
- Explorer : catégories en haut, bandeaux par catégorie avec une dizaine
  d'applis et un lien « Aller à… » (décider d'abord d'où vient
  « populaire »).

## Plus tard

- Notifications de mises à jour cohérentes avec Emporium (piste :
  DiscoverNotifier).
- Plan B d'hébergement si GitHub Actions devient payant.
- Correctifs proposés à KDE.

## À tester par le propriétaire après le lot 11

1. Fiche de Firefox (RPM installé) : le message « déjà installé depuis
   Mageia » sous l'en-tête, puis « Voir la version installée ».
2. Une appli installée en RPM et présente sur Flathub (pinta) : ouverte
   depuis une recherche, la fiche montre la source Mageia, avec Supprimer.
3. Page Sources : l'interrupteur « Logiciels non libres et codecs » active
   bien les quatre dépôts (vu dans `mageia:10` ; à revoir sur la vraie
   machine avec `dnf5 repolist` avant et après) ; **compter les demandes de
   mot de passe** (une seule attendue, c'est le seul point qu'un conteneur
   ne peut pas montrer) ; les deux interrupteurs 32 bits ; la ligne des
   micrologiciels ; « Paramètres avancés… » et son retour.
4. À propos : « Emporium 0.11.0 », « VertOurs (Raphaël Perrin) », « Basé
   sur KDE Discover 6.5.6 ».
5. La nouvelle icône dans la barre de titre et le lanceur.
6. `docs/POLKIT.md` : lancer les commandes de la fin, choisir une option.
7. `tools/check.sh` sur la vraie machine : il passe dans `mageia:10`, en
   français comme en anglais (la référence qmllint a été refaite avec le
   qmllint de Mageia, et les deux chemins clavier qui échouaient en français
   depuis le 8 déc. sont corrigés).
