<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Feuille de route d'Emporium

Mise à jour le 23 déc. 2026, après le tag de la 1.0.0. Elle reprend les choix
du propriétaire du 13 au 23 déc., dont le nouveau découpage du 23 déc. : une V2
plus légère, et une V3 après l'annonce. Ce qui n'est pas écrit ici n'est pas
décidé.

## Où on en est

**La V1 est close : version 1.0.0, 23 déc. 2026.** Le tag `emporium-v1.0.0` est
posé sur le commit de la demande de fusion 25. Il n'y a ni page « Release » sur
GitHub ni dépôt de paquets, et rien n'est annoncé. `Main` prépare la 1.0.1.

- Ce que la version contient : `CHANGELOG.md`, section 1.0.0.
- Les derniers lots, tous dans `Main` : 15 (paquet RPM, demande de fusion
  22), 16 (correctifs de l'audit V1, 23), 17 (trous des tests, scénarios de la
  VM dans la CI, 24), puis 18 (version, documents et images, 25).
- La recette est automatique : `tools/vm-acceptance.sh` joue les gestes dans
  la VM Mageia 10 du propriétaire, avec la vraie fenêtre de mot de passe, et
  rend un rapport (`docs/TESTING.md`). Passages complets les 19, 22 et 23 déc.
- L'histoire des lots, avec les preuves : `docs/internal/STATE.md` et git.

**Rythme (choix du propriétaire, 23 déc.).** Environ 3 sessions par semaine.

**Tailles : des estimations, pas des engagements.** V1.x : 3 à 4 lots. V2 : 10
à 14 lots.

**Visibilité du projet (choix du propriétaire, 15 déc.).** Le projet n'est
rendu visible (testeurs, annonces) qu'à la fin de la V2. Pas de bêta publique
après la V1.

**Procédure d'une version** : `CONTRIBUTING.md`, « Versions » et « Releases ».

## V1.x : l'indispensable

Rien ici n'empêche de se servir de la 1.0.0. Les identifiants, ici et plus bas,
sont ceux de l'audit V1 du 22 déc. ; chaque ligne se comprend sans le rapport.

### Passage à Discover 6.6

- Porter Emporium sur Discover 6.6, juste après le tag. Essayé pendant
  l'audit : la 6.6.7 se construit sur Mageia 10, 5 fichiers en conflit, une
  vraie régression à corriger (MNT-05).
- L'apporter dans `Main` par une demande de fusion squash, comme les autres :
  l'étape « rebase » de la procédure actuelle ne passe pas les règles du
  dépôt. Écrire aussi d'où viennent les tags de KDE (MNT-03).

### « Changements récents » réparé

- « Changements récents » (« What's New ») ne s'affiche jamais sur la fiche
  d'une application, comme dans Discover : à corriger en V1.x et à signaler à
  KDE (décision du propriétaire, 23 déc.).

### Les défauts de l'audit qui se voient ou qui bloquent

Reste ici ce que l'utilisateur voit, et ce qui peut bloquer ou figer Emporium.
Les autres lignes sont en V3, « Reste de l'audit ».

- Un rafraîchissement lancé par Emporium qui ne finit jamais fait attendre
  tous les appels à PackageKit, sans message (CPP-01).
- Un appel qui attend peut faire disparaître un appel plus récent de même nom
  (CPP-02).
- La date du dernier rafraîchissement forcé est écrite avant son résultat
  (CPP-05).
- L'avertissement sur les dépôts Tainted et Nonfree : un nouvel objet à chaque
  comparaison, et une comparaison en échec le cache (CPP-08).
- À l'ouverture, le bandeau « dépôts activés pour urpmi, éteints pour
  Emporium » disparaît en moins de 5 secondes, avant qu'on puisse le lire : il
  doit rester affiché (24 déc.). Piste lue dans le code, non reproduite :
  `refreshCache()` appelle `clearDistroUpgrade()`, qui émet un message vide.
- La touche Entrée n'appuie pas sur le bouton d'une boîte de dialogue qui a le
  focus ; Espace le fait (lot 16).
- L'état « Recherche des mises à jour… » ne s'affiche jamais pendant un
  rafraîchissement de PackageKit, comme dans Discover (lot 16).
- Sans dépôt Flatpak, la progression de la recherche des mises à jour reste
  sous 100 % (lot 16).
- L'icône de Cantarell est noire sur la carte sombre (UI-15).
- Page Installé : le titre et l'onglet n'ont pas le même mot, le texte du
  champ de recherche est coupé, la première ligne est teintée à l'ouverture
  (UI-16).
- Échap sur la fenêtre des licences rend le focus à la page et non à la
  tuile ; une adresse refusée devient rouge sans explication (UI-17).
- Quatre petits restes de la revue du 7 déc. dans l'en-tête, les tuiles et la
  fenêtre (UI-18).
- Contraste de quelques textes secondaires sous 4,5 pour 1 (UI-19).
- Quelques mots français diffèrent d'une page à l'autre (UI-21).

## V2 : « prête à être montrée »

Contenu fixé par le propriétaire du 16 au 23 déc. Le projet est rendu visible
à la fin de cette version.

### Préparer le code

- Découper `docs/internal/STATE.md` (MNT-08, DOC-11).
- La règle 21, « Mageia stays at the edges », dans `CLAUDE.md` : ce qui est
  propre à Mageia reste au bord du code (18 déc.).
- Avec elle : le badge « RPM » de `SoukSourceBadge.qml` vient du backend, et la
  table de `SoukSourceLabels.qml` sort dans un fichier de données (18 déc.).

### Rapide et agréable

- Étudier une mise en cache du chargement, jugé trop long (21 déc.).
- Les extensions de Plasma chargées seulement à l'ouverture de leur onglet :
  aujourd'hui, chaque démarrage contacte les serveurs de KDE
  (`docs/PRIVACY.md` ; 22 déc.).
- Fenêtre d'accueil pour les débutants (Flatpak ou RPM), case « ne plus
  afficher », réactivable dans les Préférences.
- Pourcentage pendant une mise à jour RPM : la recette du 17 déc. n'a vu que
  l'indicateur qui tourne.
- Page Installé : tri par « installé par moi » et par date d'installation
  (16 déc.).
- Moderniser la page Mises à jour, surtout la présentation des lignes, jugée
  vieillotte : commencer par deux maquettes, au choix du propriétaire
  (24 déc.).
- Flèches du clavier sur Explorer : passer d'une tuile ou d'une carte à sa
  voisine, comme sur la page Installé (22 déc., UI-06).
- Un « Paramètres avancés » par bloc (Flatpak, RPM…) au lieu d'une seule page,
  lente à s'ouvrir (16 déc.).
- « Voir les applications » d'une source : seulement dans les paramètres
  avancés (16 déc.).
- Un interrupteur « MLO » dans la page Sources : le dépôt RPM de Mageia Linux
  Online, non officiel. Éteint par défaut, avec un avertissement « non
  officiel » (23 déc.).
  - Lu dans le code de `Main` le 23 déc. : `PackageKitSourcesBackend` ne sait
    pas ajouter un dépôt RPM, seulement activer, couper ou retirer un dépôt que
    dnf connaît déjà. Parmi les sources d'Emporium, seul Flatpak sait en
    ajouter un.
  - Écrire la configuration de dnf demandera donc une étape polkit (la fenêtre
    du mot de passe) : ses fichiers appartiennent à root.
  - Les adresses des dépôts de MLO pour Mageia 10 sont à demander à MLO.
- Ouvrir les fichiers `.rpm` et les liens Flatpak par double-clic dans
  Emporium, au choix de l'utilisateur, sans gêner Discover (23 déc.). En 1.0.0,
  le lanceur du paquet ne déclare aucun type de fichier (`CHANGELOG.md`,
  section 1.0.0) : ils s'ouvrent dans Discover.
- Nouveau logo, lisible en petit et simple.

### Diffuser

- Un notificateur de mises à jour qui connaît Emporium (piste :
  DiscoverNotifier).
- Avec lui, régler la fréquence des mises à jour dans Emporium : aujourd'hui,
  « Configurer les mises à jour… » ouvre les Paramètres système de Plasma
  (24 déc.).
- Le paquet RPM construit depuis un tag et publié dans une Release GitHub
  (23 déc.). La 1.0.0 reste un tag sans page Release.
- Un dépôt Copr, pour que dnf mette Emporium à jour tout seul : après la
  Release GitHub, juste avant l'annonce (23 déc.). Lu le 23 déc. : Copr propose
  une cible `mageia-10-x86_64`, ses dépôts sont signés et un tag GitHub peut
  lancer une construction. La construction d'Emporium sur Copr n'est pas testée.
- Un essai sur de vrais PC, d'abord le PC HP du propriétaire, puis 2 ou 3
  testeurs (23 déc.).
- Un audit final, puis l'annonce.

## V3 : « plus riche », après l'annonce

- Les retours des utilisateurs, en premier.
- Explorer par catégories : bandeaux par catégorie à partir des listes de
  Flathub (populaires, tendances).
- Panier.
- Permissions Flatpak expliquées : flatpak-kcm, réglages proposés par la
  communauté, profils « verrouillé » et « pratique ».
- Réglages dnf dans les Préférences, après vérification que PackageKit les
  respecte.
- Un module Nix, désactivé par défaut (18 déc.).
- Des bulles « Pourquoi ? » sur les choix d'outils, dans un petit module à
  part, chargé seulement s'il est installé, jamais dans le produit final
  (18 déc.).
- Robot de suivi de KDE (GitHub Actions) : à chaque nouvelle version de
  Discover, il tente la fusion, lance les tests et ouvre une demande de fusion,
  ou un ticket en cas de conflit.
- Le reste de l'audit, au fil de l'eau : les listes ci-dessous.

### Reste de l'audit : le code

- 827 lignes d'Emporium sont écrites dans des fichiers de KDE, où
  `tools/check-cpp.sh` ne regarde pas (CPP-03), dont 450 dans trois fichiers
  (MNT-06).
- Après une attente, les appels sont remis en file et non lancés ; le journal
  dit le contraire (CPP-04).
- `PKResolveTransaction::start()` peut passer deux fois (CPP-06).
- Un signal trop large, `backendsChanged`, sert à relancer les listes
  (CPP-07).
- `featuredurlrc` n'est pas cherché dans le préfixe du paquet (CPP-09).
- Compléter les tests demandés par la règle 12 de `CLAUDE.md` (CPP-10).
- Deux fonctions ne servent qu'à leurs tests (CPP-11).
- Trois pages sont des copies de pages de KDE : un outil doit dire ce que KDE
  y a changé (MNT-04).
- Une liste des contournements liés à une version de PackageKit, d'AppStream
  ou de Qt, avec le moyen de savoir quand les retirer (MNT-07).
- La page Sources pilote les dépôts depuis le QML : à sortir de la page, avec
  la règle 21 de la V2 (MNT-11).
- Cinq fichiers `.h` contiennent des méthodes de classes de KDE (MNT-12).
- Dix fichiers QML de KDE sont compilés et jamais chargés (MNT-13).
- Correctifs génériques à proposer à KDE : fenêtre maximisée, barre de
  progression Flatpak, fusion des doublons.

### Reste de l'audit : les tests et la CI

- Dans plusieurs scénarios réels, le seul échec possible est un délai dépassé :
  une machine lente et un programme cassé se ressemblent (TST-02 ; cas connu :
  `busy-at-start`, dépôt lent coupé, 23 déc.).
- Les scénarios réels passent trois fois par demande de fusion, sur Flathub et
  les miroirs de Mageia du jour (TST-04).
- La couverture affichée ne compte qu'une ligne d'Emporium sur huit (TST-06).
- Le compte d'un groupe et le bouton Annuler sont lus toutes les 50 ms au lieu
  de suivre leur signal (TST-09).
- Le test de l'outil VM (environ 3 min) tourne dans trois tâches (TST-10).
- Un test unitaire absent de la liste est ignoré en silence (TST-11).
- La référence de qmllint accepte 1 435 remarques, dont 961 sans raison
  (TST-12, MNT-14).
- Rien ne vérifie le workflow, les trois outils Python et `tools/tests/*.sh`
  (TST-13).
- `cancel-in-progress` vaut aussi pour `Main` ; `sanitizers` frôle sa limite
  de 90 minutes (TST-14).
- Le script joué dans la VM n'est essayé qu'en partie par la CI (TST-15).
- Trois chemins clavier échouent en français (UI-07) ; ceux des lots 16 et 17
  n'ont été joués qu'en anglais.
- Un push coûte environ 70 minutes d'attente (MNT-09).
- 6 300 lignes de bash, avec des fonctions copiées d'un script à l'autre
  (MNT-10).
- Le contrôle de la table A accepte un fichier nommé n'importe où dans STATE
  (MNT-15).

### Reste de l'audit : le paquet

- L'outil VM essaie la construction de développement, pas le paquet (RPM-03).
- La CI installe le paquet sur une machine qui a déjà toutes les dépendances
  de construction : un `Requires` oublié ne se voit pas (RPM-04).
- « systemctl restart packagekit » après la première installation semble
  inutile (RPM-08).
- 557 ko du préfixe ne servent jamais (RPM-09).
- Deux machines ne font le même paquet que si le chemin de construction est le
  même (RPM-13).
- `emporium-polkit-keep` ne contient pas le texte de sa licence (LIC-11).

### Reste de l'audit : les documents et les licences

- `reuse lint` sur tout le dépôt échoue sur des fichiers hérités (LIC-07).
- Dix fichiers de KDE modifiés n'ont pas de note de changement datée (LIC-08).
- Une section « règle 18 » dans le modèle de demande de fusion (LIC-10,
  DOC-22).
- Licence des captures, qui montrent les icônes d'autres projets (LIC-12).
- GitHub affiche « Other » comme licence (LIC-13).
- La règle 16 nomme deux branches qui n'existent plus, et des règles du
  propriétaire ne sont écrites que dans STATE (DOC-12).
- Le README livré dans le paquet a des liens et des images qui n'y mènent
  nulle part (DOC-17).
- La phrase du README sur les licences oublie deux licences (DOC-18).
- `su` dans un document, `sudo` dans un autre (DOC-21).
- La description et les sujets du dépôt sur GitHub (DOC-23).
- Le tag de base de Discover est écrit dans quatre scripts (MNT-16) ; douze
  fichiers dérivés ne le nomment pas (MNT-17).

## Plus tard

- Interface pour défaire l'heure gardée du mot de passe (option 3 de
  `docs/POLKIT.md`).
- Plan B d'hébergement si GitHub Actions devient payant.

## Retiré (choix du propriétaire, 13 déc.)

- Multi-distribution : trop gros. Ce qui est propre à Mageia reste isolé dans
  le code.
- La sélection éditoriale d'Explorer (bannière, applications mises en avant à
  la main) : trop de travail. Si un jour, avec un contenu automatique venu de
  Flathub. La liste fixe « Sélection Mageia » reste (précisé le 22 déc.).
