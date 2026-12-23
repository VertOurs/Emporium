<!--
SPDX-FileCopyrightText: 2026 VertOurs
SPDX-License-Identifier: CC0-1.0
-->

# Le mot de passe demandé trop souvent : options

Document de décision pour le propriétaire (11 déc. 2026, complété jusqu'au
23 déc.). Le paquet `emporium` n'installe rien de ce qui est décrit ici. Un
seul réglage existe en paquet, facultatif et à demander :
`emporium-polkit-keep`, qui garde le mot de passe une heure (« Avec le paquet
RPM »). Les deux fichiers de `packaging/polkit/` sont des exemples : la
construction ne les copie nulle part.

**Décision du propriétaire (15 déc. 2026) : l'option 3**, c'est-à-dire
garder l'autorisation une heure (option A), sans rien partager entre
installer et supprimer. C'est un choix par machine, jamais livré par
défaut. Comment l'appliquer, le vérifier et revenir en arrière : voir
« Choix retenu : garder l'autorisation une heure » plus bas.

## L'heure gardée : à savoir avant de l'installer

- (a) L'heure vaut pour toute action que polkit garde (`auth_admin_keep`), de
  tout programme et pas seulement d'Emporium. Sur Mageia 10 : installer et
  supprimer un RPM, changer les dépôts, Flatpak pour tout l'ordinateur, les
  mises à jour de micrologiciel (fwupd).
- (b) Pendant l'heure, quiconque est devant la session ouverte, ou tout
  programme qui peut agir sur ses fenêtres, installe et supprime sans
  question.
- (c) Après un mot de passe tapé pour supprimer, installer est libre aussi
  (`package-remove` implique `package-install`, voir « Installer puis
  supprimer »).

## Lire ce document

Chaque affirmation cite sa source. « Non vérifié » veut dire : pas lu ni
mesuré. La première version de ce document (nuit du 11 déc.) reposait sur le
code source amont, les miroirs de Mageia étant injoignables. Le 11 déc. au
matin, tout ce qui concerne Mageia a été relu et mesuré dans un conteneur
`mageia:10` (packagekit 1.3.5-1.1.mga10, polkit 127-3.1.mga10, flatpak
1.16.6-1.3.mga10, fwupd 2.1.1-1.mga10 : `rpm -q`) ; ces passages disent
« mesuré dans mageia:10 ». Un conteneur n'a pas de session graphique : les
fenêtres de mot de passe ont été comptées plus tard, dans la VM du
propriétaire (« Mesures de la recette », et le scénario `polkit-keep` à la fin
de « Avec le paquet RPM »).

## Pourquoi le mot de passe revient

Ce n'est pas Emporium qui demande le mot de passe, c'est polkit, pour le
compte de PackageKit (paquets RPM) ou de Flatpak. Trois règles de polkit
expliquent le ressenti « toutes les 5 minutes » :

1. Une action marquée `auth_admin_keep` garde l'autorisation 5 minutes, pas
   plus (polkit, `src/polkitbackend/polkitbackendinteractiveauthority.c` :
   `expiration-seconds`, « default to 5 minutes » ; page de manuel
   `polkit(8)` : « kept for a brief period (e.g. five minutes) »).
2. L'autorisation gardée vaut pour une seule action : installer, supprimer et
   activer un dépôt sont trois actions différentes, donc trois demandes même
   à la suite (même fichier, `temporary_authorization_store_add_authorization`
   prend l'identifiant de l'action).
3. Elle vaut pour un seul processus : quitter Emporium et le relancer la fait
   perdre (même fichier, `convert_temporary_authorization_subject` : le
   demandeur est ramené à son processus ; PackageKit passe le nom de bus de
   l'appelant, `src/pk-transaction.c`, `polkit_system_bus_name_new`).

## Ce qu'Emporium déclenche

Valeurs pour une session locale active (`allow_active`). Elles sont les
mêmes en amont (fichiers `policy/org.freedesktop.packagekit.policy.in` de
PackageKit v1.3.5 et `system-helper/org.freedesktop.Flatpak.policy.in` de
Flatpak, lus dans les dépôts Git) et dans Mageia 10 : mesuré dans mageia:10
pour toutes les lignes, en lisant `/usr/share/polkit-1/actions/org.freedesktop.packagekit.policy`,
`org.freedesktop.Flatpak.policy` et `org.freedesktop.fwupd.policy` des
paquets installés. Mageia ne modifie donc pas ces réglages.

| Geste dans Emporium | Appel | Action polkit | Amont et Mageia 10 |
|---|---|---|---|
| Installer un RPM | `InstallPackages` | `org.freedesktop.packagekit.package-install` | `auth_admin_keep` |
| Supprimer un RPM | `RemovePackages` | `…packagekit.package-remove` | `auth_admin_keep` |
| Tout mettre à jour (RPM) | `UpdatePackages` | `…packagekit.system-update` | `yes` |
| Activer ou couper un dépôt | `RepoEnable` | `…packagekit.system-sources-configure` | `auth_admin_keep` |
| Rafraîchir les listes (F5) | `RefreshCache` | `…packagekit.system-sources-refresh` | `yes` |
| Installer un paquet non signé | `InstallPackages` sans `only-trusted` | `…packagekit.package-install-untrusted` | `auth_admin` |
| Accepter une clé de dépôt | `InstallSignature` | `…packagekit.system-trust-signing-key` | `auth_admin` |
| Installer une appli Flatpak | `Deploy` | `org.freedesktop.Flatpak.app-install` | `auth_admin_keep` |
| Son environnement d'exécution | `Deploy` | `…Flatpak.runtime-install` | `auth_admin_keep` |
| Mettre à jour un Flatpak | `Deploy` | `…Flatpak.app-update`, `runtime-update` | `yes` |
| Supprimer un Flatpak | `Uninstall` | `…Flatpak.app-uninstall`, `runtime-uninstall` | `auth_admin_keep` |
| Ajouter ou modifier un dépôt Flatpak | `ConfigureRemote` | `…Flatpak.configure-remote` | `auth_admin_keep` |
| Activer ou couper les mises à jour du matériel | `ModifyRemote` (fwupd) | `org.freedesktop.fwupd.modify-remote` | `auth_admin_keep` |

Correspondance appel et action : `pk_transaction_role_to_actions` dans
`src/pk-transaction.c` (PackageKit) et `flatpak_authorize_method_handler`
dans `system-helper/flatpak-system-helper.c` (Flatpak). Pour les dépôts,
Flathub et fwupd, la correspondance a aussi été mesurée dans mageia:10 : une
règle polkit de test qui note chaque demande (`polkit.log`) a vu passer
`system-sources-configure`, `Flatpak.configure-remote` et
`fwupd.modify-remote` quand les interrupteurs de la page Sources ont été
actionnés.

Conséquences (déduites de ces fichiers, non mesurées sur un écran) :

- Les mises à jour ne demandent rien. C'est ce que le propriétaire a vu le
  8 déc. (« Update All » sans mot de passe, STATE.md).
- Installer puis supprimer dans les 5 minutes : deux demandes (mesuré par le
  propriétaire le 12 déc., voir « Mesures de la recette »).
- Une appli Flatpak qui amène un nouvel environnement d'exécution : une
  seule demande. La première version de ce document en annonçait jusqu'à
  deux (`runtime-install` puis `app-install`) : c'était faux, `app-install`
  implique `runtime-install` dans le fichier de Flatpak (relu le 14 déc.), et
  le propriétaire a compté 1 par opération. Une demande de plus reste
  possible si les téléchargements durent plus de 5 minutes (non mesuré).
- Activer 4 dépôts : une seule demande si les 4 appels se suivent ; plusieurs
  fenêtres si on les lance en même temps. Emporium les enchaîne (lot 9,
  « Activer pour Emporium », et les interrupteurs de la page Sources du
  lot 11). Mesuré dans mageia:10 avec le vrai PackageKit (backend dnf5) :
  l'interrupteur « Logiciels non libres et codecs » fait 4 demandes à polkit,
  toutes pour la même action (`system-sources-configure`) et le même
  processus (Emporium), en moins de 20 secondes. Polkit garde une autorisation par
  action et par processus pendant 5 minutes : la première demande ouvre la
  fenêtre, les trois suivantes passent sans rien afficher. Confirmé
  dans la VM le 12 déc. : une seule fenêtre (« Mesures de la recette »).
- Un refus (fenêtre fermée, mauvais mot de passe) arrête l'enchaînement tout
  de suite : une seule demande, pas quatre (mesuré dans mageia:10 avec une
  règle qui refuse `system-sources-configure`).
- Couper ou réactiver les mises à jour du matériel est encore une autre
  action (`fwupd.modify-remote`) : une demande de plus.

Qui est « administrateur » : polkit demande le mot de passe d'un membre du
groupe `wheel`, et celui de root si ce groupe est vide
(`50-default.rules.in` de polkit et « fallback to root password auth » dans
`polkitbackendduktapeauthority.c`). Mageia livre ce fichier tel quel
(`/usr/share/polkit-1/rules.d/50-default.rules` du paquet polkit de
mageia:10 : `return ["unix-group:wheel"]`). Dans l'image `mageia:10` le groupe
existe et il est vide (`getent group wheel` : `wheel:x:10:`). La composition
du groupe sur la machine du propriétaire : non vérifiée (`id -nG` le dit).

## Ce que font les autres

| Distribution | Ce qui est livré | Lu dans |
|---|---|---|
| PackageKit amont, jusqu'à 1.3.2 | Règle : un membre de `wheel` en session locale active installe les paquets signés sans mot de passe (depuis 2013). | dépôt Git de PackageKit, commit `b78af414` |
| PackageKit amont, depuis 1.3.3 (donc Mageia 10) | La règle ne couvre plus que les mises à jour, pour `wheel` ou `sudo`. L'installation redemande le mot de passe. | commit `c43ce32d` du 19 oct. 2025 : « Allow admins to trigger updates without password, require password for installations » ; `policy/org.freedesktop.packagekit.rules` de v1.3.5 |
| Mageia 10 (PackageKit 1.3.5) | Les fichiers amont, sans changement : la règle de PackageKit ne couvre que les mises à jour (`wheel` ou `sudo`) ; celle de Flatpak laisse `wheel` installer, supprimer et modifier un dépôt sans mot de passe ; celle de fwupd laisse `wheel` installer un micrologiciel. `/etc/polkit-1/rules.d/` est vide. | `/usr/share/polkit-1/rules.d/` dans mageia:10 (`org.freedesktop.packagekit.rules`, `org.freedesktop.Flatpak.rules`, `org.freedesktop.fwupd.rules`, `rpm -qf` de chacun) |
| CentOS Stream 10 (PackageKit 1.2.8, base de Fedora) | L'ancienne règle amont, étendue à la suppression : `wheel` installe et supprime sans mot de passe. | `package-remove-password-prompt.patch` et `PackageKit.spec`, gitlab.com/redhat/centos-stream/rpms/PackageKit, branche `c10s` |
| Fedora (rawhide, PackageKit 1.4.1) | Fedora remet par un correctif ce que l'amont a retiré, et l'étend : un membre de `wheel` en session locale active installe, supprime et monte de version sans mot de passe. Motif donné : « It's pretty weird to prevent such an attacker from removing software, but allow installing new stuff. » | `package-inst+rem-sysupgrade-password-prompt.patch` (30 janv. 2026) et `PackageKit.spec`, src.fedoraproject.org/rpms/PackageKit, branche `rawhide`, commit `797a6fba` |
| openSUSE | Installation et suppression : `auth_admin_keep` dans les trois profils (easy, standard, restrictive) ; seules les mises à jour sont libres. Le fichier de règles de PackageKit est retiré du paquet. Pour Flatpak, la règle `wheel` est gardée et étendue aux mises à jour. | github.com/openSUSE/polkit-default-privs, `profiles/` ; `PackageKit.spec` et `flatpak.spec` de Factory |
| Ubuntu et Kubuntu 26.04 | Plus strict que l'amont : suppression en `auth_admin` (jamais gardée), mises à jour en `auth_admin_keep` mais libres pour le groupe `sudo` par la règle amont. Flatpak : installation et suppression libres pour le groupe `sudo`. | fichiers installés dans un conteneur `ubuntu:26.04` (`pkaction --verbose`, `/usr/share/polkit-1/rules.d/`) |
| Debian | Même choix qu'Ubuntu depuis 2013 : « Always ask for password when installing packages […] since apparently software on servers started using PackageKit too ». | `debian/changelog` de packagekit, lu dans une copie sur GitHub (deepin-community) ; le dépôt de Debian lui-même : non vérifié |
| KDE neon | Non vérifié. | |
| dnf5 (hors PackageKit) | Le paquet `dnf5daemon-server-polkit` laisse `wheel` installer depuis les dépôts de confiance sans mot de passe. Il existe dans Mageia 10 (`dnf repoquery dnf5daemon-server-polkit`) ; Emporium ne passe pas par dnf5daemon. | `dnf5daemon-server/polkit/org.rpm.dnf.v0.rules`, github.com/rpm-software-management/dnf5 |

En résumé : laisser les administrateurs installer sans mot de passe a été le
réglage amont pendant douze ans et reste celui de Fedora et de CentOS Stream ;
Debian, Ubuntu et openSUSE ont choisi de toujours demander, et Mageia 10 suit
l'amont actuel (elle demande). Tous laissent les
mises à jour libres, et presque tous laissent Flatpak libre pour le groupe
des administrateurs.

## Options

### A. Garder le mot de passe plus longtemps

Fichier `packaging/polkit/polkitd.conf.example`, à copier en
`/etc/polkit-1/polkitd.conf` :

```ini
[Polkitd]
ExpirationSeconds=3600
```

- Effet : une heure au lieu de 5 minutes. Une demande par type d'action
  (installer, supprimer, dépôts) et par lancement d'Emporium.
- Existe depuis polkit 127 (`NEWS.md` de polkit : « INI config file support
  for polkitd with configurable auth expiration timer » ; page de manuel
  `polkitd.conf(5)`). Mesuré dans mageia:10 : le paquet polkit 127 de
  Mageia livre `/usr/share/polkit-1/polkitd.conf` avec la ligne
  `#ExpirationSeconds=300` en commentaire, son binaire contient la clé et le
  chemin `/etc/polkit-1/polkitd.conf` (`strings /usr/lib/polkit-1/polkitd`),
  et `polkitd` démarre sans message d'erreur avec le fichier proposé.
  L'effet a été mesuré dans la VM du propriétaire, les 16 et 23 déc. (« Avec
  le paquet RPM »).
- Risque : celui d'une session laissée ouverte (« L'heure gardée : à savoir
  avant de l'installer »). Le réglage vaut pour tous les programmes qui
  passent par polkit, pas seulement Emporium : pendant une heure après un mot
  de passe, le même programme refait la même action sans redemander.
- Pour revenir en arrière : supprimer le fichier, `systemctl restart polkit`.

### B. Laisser le groupe wheel installer sans mot de passe

Fichier `packaging/polkit/49-emporium-wheel.rules`, à copier dans
`/etc/polkit-1/rules.d/`, après avoir ajouté l'utilisateur au groupe
(`usermod -aG wheel <utilisateur>`, puis fermer et rouvrir la session).

- Effet : en session locale active, un membre de `wheel` installe et met à
  jour des paquets signés sans aucune demande. Deux lignes commentées dans le
  fichier ajoutent la suppression et les dépôts.
- Ce qui redemande toujours le mot de passe : un paquet non signé, une
  nouvelle clé de dépôt, une montée de version de la distribution.
- Vérifié avec le polkit 127 de Mageia (mesuré dans mageia:10, et la nuit
  d'avant dans un conteneur Ubuntu 26.04, mêmes réponses) : le fichier tel
  quel se charge sans erreur dans le journal de `polkitd` et, dans un
  conteneur, ne change rien (`auth_admin` partout, puisque la session n'y est
  ni active ni locale) ; sans les deux conditions de session, `pkcheck`
  répond `yes` pour `package-install` et `system-update` à un membre de
  `wheel`, et `auth_admin` pour `package-remove`, `package-install-untrusted`
  et `system-sources-configure`, et pour tout à un utilisateur hors du
  groupe. Les conditions « active » et « locale » sont celles de la règle
  amont ; elles n'ont pas pu être exercées.
- Risque : moyen. N'importe quel programme lancé dans la session (un script,
  une extension, une appli compromise) peut installer sans rien demander
  n'importe quel paquet signé des dépôts activés. Il ne peut pas installer un
  RPM venu d'ailleurs. C'est la raison donnée par Debian pour l'avoir retiré,
  et l'amont a suivi en 2025.
- Autres effets d'entrer dans `wheel` : polkit demandera le mot de passe de
  l'utilisateur au lieu de celui de root pour toutes les actions
  d'administration (règle par défaut de polkit, voir plus haut), et la règle
  de Flatpak laissera installer et supprimer des Flatpak sans mot de passe :
  Mageia garde le groupe par défaut, `wheel` (mesuré dans mageia:10,
  `org.freedesktop.Flatpak.rules` du paquet flatpak). De même pour les
  micrologiciels (`org.freedesktop.fwupd.rules`). Effet sur `sudo` : non
  vérifié. Pour éviter ces effets, remplacer `wheel` dans le
  fichier par un groupe créé pour l'occasion.
- Pour revenir en arrière : supprimer le fichier (polkit relit le dossier
  tout seul, `polkit(8)` : « All of these directories are monitored »).

### C. A et B ensemble

B supprime les demandes pour installer et mettre à jour ; A espace celles qui
restent (supprimer, dépôts, Flatpak si le groupe ne le couvre pas).

### D. Ne rien changer

Le comportement actuel est celui que l'amont, Debian, Ubuntu et openSUSE ont
choisi. Emporium fait déjà sa part : une seule demande pour un groupe de
dépôts.

### Écarté

- Répondre `yes` à tout le monde, sans condition de groupe : n'importe quel
  compte de la machine installerait des logiciels.
- Faire porter l'autorisation par Emporium (un assistant privilégié à lui) :
  du code de sécurité nouveau pour un problème que polkit sait régler.

## Mesures de la recette du 12 déc. 2026

Comptées par le propriétaire dans une VM Mageia 10 neuve (Plasma 6.5.5), sur
la branche `claude/lot11-finishing` au commit `85cc19d`. Les explications
viennent des fichiers de Mageia relus le 14 déc. dans un conteneur
`mageia:10` (packagekit 1.3.5-1.1.mga10, flatpak 1.16.6-1.3.mga10, polkit
127-3.1.mga10) ; « déduit » veut dire : expliqué par ces fichiers, pas
mesuré une seconde fois.

| Geste | Mots de passe demandés | Pourquoi |
|---|---|---|
| Installer un RPM | 1 | action `package-install`, `auth_admin_keep` |
| Supprimer un RPM juste après | 1 de plus | autre action, `package-remove` : l'autorisation gardée 5 minutes vaut pour une action, pas pour sa voisine |
| Activer les 4 dépôts non libres | 1 seul | quatre fois la même action, `system-sources-configure`, par le même programme, en moins de 5 minutes : la première autorisation sert aux trois suivantes. C'est ce que le lot 11 attendait sans avoir pu le compter |
| Les désactiver | 0 | déduit : même action, autorisation encore gardée. Passé 5 minutes, il faut s'attendre à 1 |
| Une opération Flatpak | 1 par opération | installer une appli demande une fois, même quand son environnement d'exécution vient avec : dans `org.freedesktop.Flatpak.policy`, `app-install` porte l'annotation `org.freedesktop.policykit.imply` vers `runtime-install`, `runtime-update` et `app-update` (le lot 11 annonçait « jusqu'à deux demandes » : c'était faux). Supprimer est une autre action, `app-uninstall` |

Non mesuré : deux installations Flatpak à la suite, en moins de 5 minutes
(attendu : 0 pour la seconde, même action) ; supprimer un RPM puis en
installer un (attendu : 1 seul, voir ci-dessous).

### Installer puis supprimer : pourquoi deux demandes, et les options

L'annotation `imply` de polkit dit qu'être autorisé pour une action vaut
aussi pour celles qu'elle nomme (`polkit(8)` ; dans le code,
`check_authorization_sync`, « implied by another action that the subject is
authorized for »). Le fichier de PackageKit s'en sert dans un seul sens :
`package-remove` implique `package-install`, pas l'inverse
(`/usr/share/polkit-1/actions/org.freedesktop.packagekit.policy`, identique
à l'amont). Donc :

- supprimer puis installer : 1 demande (déduit) ;
- installer puis supprimer : 2 demandes (mesuré le 12 déc.).

Ce sens unique est voulu par l'amont : le commentaire de l'action
`package-remove` dit que supprimer des paquets « peut rendre le système
impossible à démarrer ou empêcher d'autres applications de fonctionner », et
recommande même de fermer l'outil après une suppression.

Quatre façons de traiter ces deux demandes à la suite :

1. **Règle `wheel` étendue à la suppression.** C'est l'option B avec la ligne
   `package-remove` décommentée dans
   `packaging/polkit/49-emporium-wheel.rules`.
   Effet : 0 demande pour installer comme pour supprimer, pour un membre du
   groupe, en session locale active.
   Risque : le plus élevé des quatre. Tout programme lancé dans la session
   peut supprimer n'importe quel paquet sans que rien ne s'affiche, y compris
   ceux dont le système a besoin : c'est exactement ce contre quoi le
   commentaire de l'amont met en garde. Emporium refuse de supprimer les
   paquets marqués critiques, mais la règle vaut pour tous les programmes qui
   parlent à PackageKit, pas seulement pour lui.

2. **Une seule autorisation pour les deux (`auth_admin_keep` partagé).**
   Il faudrait que `package-install` implique `package-remove`, ou qu'une
   action commune implique les deux.
   Effet : 1 demande, puis installer et supprimer pendant 5 minutes (ou une
   heure avec l'option A) dans le même lancement d'Emporium.
   Limite : polkit ne sait pas le faire par une règle. Une règle de
   `/etc/polkit-1/rules.d/` répond pour une action à la fois et ne voit pas
   les autorisations gardées ; l'annotation `imply` se trouve dans le fichier
   `.policy`, qui appartient au paquet `packagekit` et n'a pas d'équivalent
   dans `/etc`. Le modifier à la main tient jusqu'à la prochaine mise à jour
   de ce paquet ; le faire durablement est une décision des empaqueteurs de
   Mageia (ou un fichier `.policy` à part, livré par un paquet d'Emporium,
   qui définirait une action commune : faisable, mais c'est élargir ce
   qu'un mot de passe autorise sur toutes les machines où le paquet est
   installé, donc pas un réglage par défaut).
   Risque : moyen. Après un mot de passe tapé pour installer, le même
   programme peut supprimer sans redemander tant que l'autorisation est
   gardée. Personne ne peut le faire sans ce premier mot de passe.

3. **Garder plus longtemps (option A), sans rien partager.**
   Effet : toujours 2 demandes la première fois (une pour installer, une
   pour supprimer), puis plus aucune pendant une heure dans le même
   lancement d'Emporium.
   Risque : celui de l'option A.

4. **Rien.**
   Effet : 2 demandes pour installer puis supprimer à la suite, comme
   aujourd'hui, comme en amont, sur Debian, Ubuntu et openSUSE.
   Risque : aucun de plus.

Aucune règle installée n'a été changée le 14 déc. : le propriétaire tranche.
Tranché le 15 déc. : option 3 (section suivante).
À noter pour ce choix : depuis le 14 déc., le bouton Annuler d'Emporium est
grisé dès que dnf travaille (le backend dnf5 de PackageKit ne sait pas
s'arrêter) ; une suppression lancée va donc à son terme. Cela pèse en faveur
d'une demande de mot de passe qui reste propre à la suppression (options 3
ou 4).

## Choix retenu : garder l'autorisation une heure

Décision du propriétaire, 15 déc. 2026 : l'option 3 ci-dessus. Le mot de
passe reste demandé une fois pour installer et une fois pour supprimer,
puis plus pendant une heure dans le même lancement d'Emporium. Rien n'est
ajouté à ce que polkit partage déjà : supprimer donne aussi le droit
d'installer, pas l'inverse.

Ce réglage se fait machine par machine, par son administrateur : avec le
paquet facultatif `emporium-polkit-keep` (« Avec le paquet RPM »), ou à la
main (« Appliquer sur une machine »). Le paquet `emporium` ne l'amène jamais
(voir « Recommandation », point 3) : il vaut pour tous les programmes qui
passent par polkit, pas seulement pour Emporium.

### Où polkit lit ce réglage

Lu le 15 déc. dans le code de polkit 127 tel que Mageia 10 le livre
(`polkit-127-3.1.mga10.src.rpm`, `src/polkitbackend/polkitd.c`, fonction
`parse_expiration_seconds`) et dans `polkitd.conf(5)` :

- polkitd cherche la clé `ExpirationSeconds` de la section `[Polkitd]`
  dans `/etc/polkit-1/polkitd.conf`, puis dans
  `/run/polkit-1/polkitd.conf`, puis dans
  `/usr/share/polkit-1/polkitd.conf`. Le premier fichier qui contient la
  clé l'emporte. (La page de manuel écrit `/usr/lib/polkit-1/polkitd.conf`
  pour le troisième ; le code et le paquet de Mageia disent `/usr/share`.)
- Il n'y a pas de répertoire de fragments (pas de `polkitd.conf.d`). Un
  fichier ne peut donc pas « s'ajouter » dans `/etc` à côté de celui de
  l'administrateur : `/etc/polkit-1/polkitd.conf` est son fichier, il n'y
  en a qu'un.
- Ce qui peut s'ajouter sans y toucher, c'est `/run/polkit-1/polkitd.conf` :
  il n'est lu que si le fichier de `/etc` n'existe pas ou n'a pas la clé.
  Le paquet facultatif `emporium-polkit-keep` le crée à chaque démarrage
  (« Avec le paquet RPM » ci-dessous).
- Sur une Mageia 10 neuve, `/etc/polkit-1/polkitd.conf` n'existe pas
  (mesuré dans mageia:10 : `/etc/polkit-1/` ne contient que `rules.d`), et
  le fichier de `/usr/share` a la clé en commentaire : la valeur est celle
  du programme, 300 secondes.
- La valeur est lue au démarrage de polkitd et à chaque rechargement
  (`systemctl reload polkit.service`). Mesuré le 22 déc. dans un conteneur
  mageia:10 avec systemd (`pkcheck --list-temp` après un mot de passe) :
  - lien créé puis rechargement : « 59 min 59 sec », polkitd n'a pas
    redémarré, ce qu'il avait autorisé est gardé ;
  - lien retiré puis rechargement : encore « 59 min 59 sec ». Sans fichier
    qui contient la clé, polkitd garde la dernière valeur lue ;
  - lien retiré puis redémarrage : « 4 min 59 sec ».
  Pour appliquer, un rechargement suffit ; pour revenir en arrière, il faut
  un redémarrage.

### Appliquer sur une machine

Rien à installer : polkit 127 fait partie de Mageia 10 (`rpm -q polkit`
répond `polkit-127-…`). S'il manquait, `dnf install polkit`.

En root, depuis le dossier des sources d'Emporium (`su`, sans tiret : `su -`
change de dossier, et le chemin de l'exemple ne serait plus trouvé) :

```sh
# 1. Le fichier existe-t-il déjà ? Sur une Mageia 10 neuve : non.
ls -l /etc/polkit-1/polkitd.conf

# 2a. Il n'existe pas : copier l'exemple.
install -m 644 packaging/polkit/polkitd.conf.example /etc/polkit-1/polkitd.conf

# 2b. Il existe : ne pas l'écraser. L'ouvrir et mettre, dans la section
#     [Polkitd], la ligne  ExpirationSeconds=3600

# 3. Faire relire le réglage.
systemctl restart polkit
```

Redémarrer polkit fait oublier les autorisations en cours : le prochain
mot de passe sera redemandé une fois. Non vérifié sur une vraie session :
l'effet sur les fenêtres de mot de passe déjà ouvertes ; le faire quand
aucune n'est ouverte.

### Vérifier

```sh
grep ExpirationSeconds /etc/polkit-1/polkitd.conf   # ExpirationSeconds=3600
systemctl status polkit                             # « active (running) »
journalctl -b -u polkit | grep -i "ExpirationSeconds"   # rien : pas d'erreur de lecture
```

Puis, dans la session graphique : installer une application RPM depuis
Emporium (le mot de passe est demandé), et taper dans un terminal de la
même session :

```sh
pkcheck --list-temp
```

La commande liste les autorisations gardées, avec pour chacune une ligne
`expires:` (lu dans `src/programs/pkcheck.c`). Attendu : environ une heure
(« 59 min … »), contre 5 minutes sans le réglage. Dernier contrôle, celui
qui compte : attendre 6 minutes, installer une autre application RPM sans
fermer Emporium ; aucun mot de passe ne doit être demandé.

Vérifié par le propriétaire dans la VM, le 16 déc. : `pkcheck --list-temp`
annonce l'heure, et une seconde installation 6 minutes plus tard ne demande
rien (`docs/internal/STATE.md`, « Lot 13 »).

### Revenir en arrière

En root :

```sh
# Si le fichier ne contient que le réglage copié depuis l'exemple :
rm /etc/polkit-1/polkitd.conf
# Sinon : y retirer (ou commenter avec #) la ligne ExpirationSeconds=3600

systemctl restart polkit
```

Vérifier comme ci-dessus : après un mot de passe, `pkcheck --list-temp`
doit de nouveau annoncer une expiration dans 5 minutes environ.

### Avec le paquet RPM

Depuis le lot 15, le même réglage existe en paquet : `emporium-polkit-keep`.
Il est facultatif. Le paquet `emporium` ne l'exige pas et ne le recommande
pas : il n'arrive jamais tout seul, il faut le demander. Il n'écrit rien
dans `/etc`.

Ce qu'il installe (`rpm -ql emporium-polkit-keep`) :

- `/usr/share/emporium-polkit-keep/polkitd.conf` : la section `[Polkitd]`
  et la ligne `ExpirationSeconds=3600`, avec en commentaire ce que fait le
  réglage et pour qui ;
- `/usr/lib/tmpfiles.d/emporium-polkit-keep.conf` : à chaque démarrage de
  la machine, systemd refait le lien `/run/polkit-1/polkitd.conf` vers le
  fichier ci-dessus (`/run` est vide à chaque démarrage).

Installer, après avoir lu « L'heure gardée : à savoir avant de l'installer ».
Aucun dépôt ne propose ce paquet : il se construit avec
`tools/build-rpm.sh`, qui écrit son chemin à la fin. Depuis le dossier des
sources d'Emporium :

```sh
tools/build-rpm.sh
sudo dnf install ./build-rpm/RPMS/noarch/emporium-polkit-keep-*.noarch.rpm
```

À l'installation et à chaque mise à jour, le paquet crée le lien tout de
suite, puis fait relire le réglage à polkit s'il tourne (`systemctl
try-reload-or-restart polkit.service`, depuis le lot 17). Les
autorisations en cours sont gardées, avec leur durée d'origine : l'heure
vaut à partir du prochain mot de passe.

Vérifier :

```sh
readlink /run/polkit-1/polkitd.conf                    # /usr/share/emporium-polkit-keep/polkitd.conf
grep ExpirationSeconds /run/polkit-1/polkitd.conf      # ExpirationSeconds=3600
```

Puis, comme dans « Vérifier » ci-dessus : installer une application RPM
depuis Emporium, et `pkcheck --list-temp` doit annoncer une expiration
dans une heure environ (« 59 min … »).

Le fichier de `/etc` passe avant. Si l'administrateur a un
`/etc/polkit-1/polkitd.conf` avec la clé `ExpirationSeconds`, c'est sa
valeur qui vaut, et le paquet ne change rien : il ne crée, ne modifie et ne
possède aucun fichier de `/etc`. De même, si `/run/polkit-1/polkitd.conf`
existe déjà et n'est pas le lien du paquet, il est laissé tel quel.

Revenir en arrière :

```sh
sudo dnf remove emporium-polkit-keep
```

Le paquet retire le lien (seulement si c'est le sien) et redémarre polkit
(`systemctl try-restart polkit.service`) : la durée revient à 5 minutes.
Un rechargement ne suffirait pas (« Où polkit lit ce réglage ») ; les
autorisations en cours sont oubliées, le prochain mot de passe sera
redemandé une fois.

Le réglage se vérifie sans geste dans la VM : le scénario `polkit-keep` de
`tools/vm-acceptance.sh` pose le même lien, installe KMines (une fenêtre),
lit `pkcheck --list-temp`, attend plus de 5 minutes, installe KLines
(aucune fenêtre), puis retire le lien et vérifie que `/etc/polkit-1/` n'a
pas changé. Résultat dans la VM du propriétaire, le 23 déc. (passage
`20261223-130225`, sur `11de1eb`) : « RESULT: PASS (9 checks) ».

- « expires in 59 min » après le mot de passe de KMines ;
- KLines installé plus de 5 minutes après ce mot de passe, sans fenêtre ;
- réglage retiré proprement : « as at the start: no
  /run/polkit-1/polkitd.conf, no /etc/polkit-1/polkitd.conf, /etc/polkit-1
  unchanged, 300 s read, polkitd not restarted ».

Vérifié le 21 déc. dans un conteneur mageia:10 par `tools/check-rpm.sh` :
après l'installation le lien existe et donne `ExpirationSeconds=3600`,
l'utilisateur `polkitd` peut le lire, aucun `/etc/polkit-1/polkitd.conf`
n'est créé, un fichier de l'administrateur (dans `/etc` ou dans `/run`)
n'est pas touché, et après la suppression le lien a disparu. L'heure
elle-même est vérifiée par le scénario ci-dessus, qui pose le lien sans
installer le paquet. Non vérifié : le redémarrage de polkit que fait `dnf
remove emporium-polkit-keep`, dans une session ouverte.

`packaging/polkit/polkitd.conf.example` reste pour qui compile Emporium
sans le paquet (« Appliquer sur une machine » ci-dessus).

## Recommandation

1. D'abord l'option A. Elle répond au reproche (« toutes les 5 minutes ») et
   se retire en une commande. Verrouiller la session en partant.
2. Si le propriétaire est seul sur sa machine et veut zéro demande pour
   installer : ajouter l'option B, de préférence avec un groupe à part
   plutôt que `wheel`, et sans les deux lignes commentées.
3. À ne pas livrer par défaut dans un paquet d'Emporium : c'est un choix du
   propriétaire de chaque machine, et Mageia a suivi l'amont.

## À faire sur la vraie machine

Commandes lancées dans le conteneur `mageia:10` le 11 déc. (sauf `id -nG`,
qui dépend du compte) :

```sh
id -nG                                  # suis-je dans wheel ?
rpm -q polkit packagekit flatpak        # versions (sur Mageia)
pkaction --verbose --action-id org.freedesktop.packagekit.package-install
pkaction --verbose --action-id org.freedesktop.packagekit.package-remove
pkaction --verbose --action-id org.freedesktop.packagekit.system-sources-configure
pkaction --verbose --action-id org.freedesktop.Flatpak.app-install
grep -l -r -E "wheel|sudo" /usr/share/polkit-1/rules.d/ /etc/polkit-1/rules.d/
```

Puis, avec l'option choisie : installer une appli RPM, attendre 6 minutes,
en installer une autre, et compter les demandes.
