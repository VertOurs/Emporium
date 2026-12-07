[Desktop Entry]
Name=Souk
GenericName=Software Center
GenericName[fr]=Logithèque
Comment=Install and remove apps and add-ons
Comment[fr]=Installer et supprimer des applications et des modules
MimeType=@DesktopMimeType@
Exec=@DesktopExec@
Icon=plasmadiscover
Type=Application
InitialPreference=4
NoDisplay=@DesktopNoDisplay@
Actions=Updates;
SingleMainWindow=true
Categories=Qt;KDE;System;
Keywords=program;software;store;repository;package;add;install;uninstall;remove;update;apps;applications;games;flatpak;rpm;addons;add-ons;firmware;
Keywords[fr]=programme;logiciel;boutique;dépôt;paquet;ajouter;installer;désinstaller;supprimer;mise à jour;applications;jeux;flatpak;rpm;modules;micrologiciel;

[Desktop Action Updates]
Name=See Available Updates
Name[fr]=Voir les mises à jour disponibles
Icon=update-low
Exec=souk --mode update
