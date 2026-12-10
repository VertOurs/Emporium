<!--
SPDX-FileCopyrightText: 2026 VertOurs (Raphaël Perrin)
SPDX-License-Identifier: CC0-1.0
-->

# Le mot de passe demandé trop souvent : options

Document de décision pour le propriétaire (11 déc. 2026). Rien de ce qui est
décrit ici n'est installé par Emporium : les deux fichiers proposés sont dans
`packaging/polkit/` et ne sont copiés nulle part par la construction.

Chaque affirmation cite sa source. « Non vérifié » veut dire : pas lu ni
mesuré cette nuit. Les miroirs de Mageia n'étaient pas joignables depuis la
session, donc rien n'a été mesuré sur les paquets de Mageia eux-mêmes ; les
valeurs de Mageia viennent de la mesure du 8 déc. (STATE.md, « Updates tab »)
et du code source amont des mêmes versions.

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

Valeurs pour une session locale active (`allow_active`). Colonne « amont » :
fichiers `policy/org.freedesktop.packagekit.policy.in` de PackageKit v1.3.5
et `system-helper/org.freedesktop.Flatpak.policy.in` de Flatpak (lus dans les
dépôts Git). Mageia 10 livre packagekit 1.3.5, polkit 127 et flatpak 1.16.6
(`urpmq -r packagekit polkit flatpak` dans `mageia:10`). Que Mageia ne modifie
pas ces fichiers : mesuré le 8 déc. pour `system-update`, `package-install` et
`package-remove` (`pkaction --verbose`), non vérifié pour le reste.

| Geste dans Emporium | Appel | Action polkit | Amont |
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

Correspondance appel et action : `pk_transaction_role_to_actions` dans
`src/pk-transaction.c` (PackageKit) et `flatpak_authorize_method_handler`
dans `system-helper/flatpak-system-helper.c` (Flatpak).

Conséquences (déduites de ces fichiers, non mesurées sur un écran) :

- Les mises à jour ne demandent rien. C'est ce que le propriétaire a vu le
  8 déc. (« Update All » sans mot de passe, STATE.md).
- Installer puis supprimer dans les 5 minutes : deux demandes.
- Une appli Flatpak qui amène un nouvel environnement d'exécution : jusqu'à
  deux demandes pour un seul clic (`runtime-install` puis `app-install`), et
  une de plus si les téléchargements durent plus de 5 minutes.
- Activer 4 dépôts : une seule demande si les 4 appels se suivent ; plusieurs
  fenêtres si on les lance en même temps. Emporium les enchaîne (lot 9,
  « Activer pour Emporium », et les interrupteurs de la page Sources du
  lot 11).

Qui est « administrateur » : polkit demande le mot de passe d'un membre du
groupe `wheel`, et celui de root si ce groupe est vide
(`50-default.rules.in` de polkit et « fallback to root password auth » dans
`polkitbackendduktapeauthority.c`). Dans l'image `mageia:10` le groupe existe
et il est vide (`getent group wheel` : `wheel:x:10:`). Le fichier livré par
Mageia et la composition du groupe sur la machine du propriétaire : non
vérifiés (`id -nG` le dit).

## Ce que font les autres

| Distribution | Ce qui est livré | Lu dans |
|---|---|---|
| PackageKit amont, jusqu'à 1.3.2 | Règle : un membre de `wheel` en session locale active installe les paquets signés sans mot de passe (depuis 2013). | dépôt Git de PackageKit, commit `b78af414` |
| PackageKit amont, depuis 1.3.3 (donc Mageia 10) | La règle ne couvre plus que les mises à jour, pour `wheel` ou `sudo`. L'installation redemande le mot de passe. | commit `c43ce32d` du 19 oct. 2025 : « Allow admins to trigger updates without password, require password for installations » ; `policy/org.freedesktop.packagekit.rules` de v1.3.5 |
| CentOS Stream 10 (PackageKit 1.2.8, base de Fedora) | L'ancienne règle amont, étendue à la suppression : `wheel` installe et supprime sans mot de passe. | `package-remove-password-prompt.patch` et `PackageKit.spec`, gitlab.com/redhat/centos-stream/rpms/PackageKit, branche `c10s` |
| Fedora actuelle | Non vérifié (src.fedoraproject.org injoignable). | |
| openSUSE | Installation et suppression : `auth_admin_keep` dans les trois profils (easy, standard, restrictive) ; seules les mises à jour sont libres. Le fichier de règles de PackageKit est retiré du paquet. Pour Flatpak, la règle `wheel` est gardée et étendue aux mises à jour. | github.com/openSUSE/polkit-default-privs, `profiles/` ; `PackageKit.spec` et `flatpak.spec` de Factory |
| Ubuntu et Kubuntu 26.04 | Plus strict que l'amont : suppression en `auth_admin` (jamais gardée), mises à jour en `auth_admin_keep` mais libres pour le groupe `sudo` par la règle amont. Flatpak : installation et suppression libres pour le groupe `sudo`. | fichiers installés dans un conteneur `ubuntu:26.04` (`pkaction --verbose`, `/usr/share/polkit-1/rules.d/`) |
| Debian | Même choix qu'Ubuntu depuis 2013 : « Always ask for password when installing packages […] since apparently software on servers started using PackageKit too ». | `debian/changelog` de packagekit, lu dans une copie sur GitHub (deepin-community) ; le dépôt de Debian lui-même : non vérifié |
| KDE neon | Non vérifié. | |
| dnf5 (hors PackageKit) | Le paquet `dnf5daemon-server-polkit` laisse `wheel` installer depuis les dépôts de confiance sans mot de passe. Il existe dans Mageia 10 (`urpmq -r dnf5daemon-server-polkit`) ; Emporium ne passe pas par dnf5daemon. | `dnf5daemon-server/polkit/org.rpm.dnf.v0.rules`, github.com/rpm-software-management/dnf5 |

En résumé : laisser les administrateurs installer sans mot de passe a été le
réglage amont pendant douze ans et reste celui de la famille Red Hat lue ici ;
Debian, Ubuntu et openSUSE ont choisi de toujours demander. Tous laissent les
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
  `polkitd.conf(5)`). Mageia 10 a polkit 127. Le binaire de polkit 127
  d'Ubuntu contient bien la clé (`strings /usr/lib/polkit-1/polkitd`).
  L'effet lui-même n'a pas été mesuré : il faut une vraie session.
- Risque : faible. Le réglage vaut pour tous les programmes qui passent par
  polkit, pas seulement Emporium : pendant une heure après un mot de passe,
  le même programme refait la même action sans redemander. Personne de plus
  n'obtient de droit.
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
- Vérifié cette nuit avec polkit 127 dans un conteneur Ubuntu 26.04 : le
  fichier tel quel se charge sans erreur dans le journal de `polkitd` ; sans
  les deux conditions de session (un conteneur n'a pas de session logind),
  `pkcheck` répond `yes` pour `package-install` et `system-update` à un
  membre de `wheel`, et `auth_admin` pour `package-remove`, pour
  `package-install-untrusted` et pour un utilisateur hors du groupe. Les
  conditions « active » et « locale » sont celles de la règle amont ; elles
  n'ont pas pu être exercées.
- Risque : moyen. N'importe quel programme lancé dans la session (un script,
  une extension, une appli compromise) peut installer sans rien demander
  n'importe quel paquet signé des dépôts activés. Il ne peut pas installer un
  RPM venu d'ailleurs. C'est la raison donnée par Debian pour l'avoir retiré,
  et l'amont a suivi en 2025.
- Autres effets d'entrer dans `wheel` : polkit demandera le mot de passe de
  l'utilisateur au lieu de celui de root pour toutes les actions
  d'administration (règle par défaut de polkit, voir plus haut), et la règle
  de Flatpak laissera installer et supprimer des Flatpak sans mot de passe si
  Mageia garde le groupe par défaut (`privileged_group`, `wheel` dans
  `meson_options.txt` de Flatpak ; le réglage de Mageia : non vérifié). Effet
  sur `sudo` : non vérifié. Pour éviter ces effets, remplacer `wheel` dans le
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

## Recommandation

1. D'abord l'option A. Elle répond au reproche (« toutes les 5 minutes »),
   ne donne de droit à personne et se retire en une commande.
2. Si le propriétaire est seul sur sa machine et veut zéro demande pour
   installer : ajouter l'option B, de préférence avec un groupe à part
   plutôt que `wheel`, et sans les deux lignes commentées.
3. À ne pas livrer par défaut dans un paquet d'Emporium : c'est un choix du
   propriétaire de chaque machine, et Mageia a suivi l'amont.

## À faire sur la vraie machine

Commandes lancées cette nuit dans le conteneur Ubuntu (elles existent à
l'identique sur Mageia, non lancées là-bas) :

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
