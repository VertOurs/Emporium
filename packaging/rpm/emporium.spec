# SPDX-FileCopyrightText: 2026 VertOurs
# SPDX-License-Identifier: BSD-3-Clause
#
# Emporium for Mageia 10, next to the package "discover" of the distribution.
# Built by tools/build-rpm.sh, checked by tools/check-rpm.sh.
#
# Everything goes into a prefix of its own, %%{_libdir}/emporium: installed
# into /usr, 254 of the 263 files would have the path of a file of
# "discover". Four files only are outside the prefix, none of them in
# "discover": the launcher /usr/bin/emporium, its desktop file, the metainfo
# file and the icon (docs/internal/STATE.md, "Lot 15 (RPM)").
#
# The program finds its parts in the prefix by itself (RUNPATH, and
# libdiscover/EmporiumPrefix.h): there is no wrapper script and no
# environment variable.

%global emporium_prefix %{_libdir}/emporium
%global keep_dir %{_datadir}/emporium-polkit-keep

# No link under /usr/lib/.build-id: they would be files outside the prefix.
%global _build_id_links none
# No -debuginfo and -debugsource packages: their files are outside the
# prefix too, and nothing publishes them. rpm still strips the debugging
# information; the symbol tables stay, for the backtrace of a crash.
%global debug_package %{nil}

# The libraries of the prefix are private. Without these two lines the
# package would say it provides libDiscoverCommon.so, as "discover" does,
# and dnf could take it for the library of Discover.
%global __provides_exclude_from ^%{emporium_prefix}/
%global __requires_exclude ^libDiscover(Common|Notifiers)\.so

Name:           emporium
# The same number as EMPORIUM_VERSION in EmporiumVersion.cmake (tools/check.sh compares them)
Version:        1.0.1
# 1 for a build of the tag emporium-v<version>. tools/build-rpm.sh gives any
# other commit a release that carries its date and its short sha and stays
# below 1 (emporium_release, see the header of that script).
Release:        %mkrel %{?emporium_release}%{!?emporium_release:1}
Summary:        Software center for Mageia, a new interface on the engine of KDE Discover
Group:          Graphical desktop/KDE
# SPDX, as COPYING says it: the built program is under version 3 of the GPL
# only (its source files offer version 2 or 3, and one file compiled in is
# LGPL-3.0-or-later, which version 2 only does not accept)
License:        GPL-3.0-only
URL:            https://github.com/VertOurs/Emporium
# Made by tools/build-rpm.sh with "git archive"
Source0:        %{name}-%{version}.tar.gz

# The tools of the build (TOOLS in tools/build-mageia.sh)
BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  gcc-c++
BuildRequires:  extra-cmake-modules
BuildRequires:  gettext
BuildRequires:  desktop-file-utils

# What the CMakeLists.txt files look for (BUILD_REQUIRES in tools/build-mageia.sh)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  cmake(Qt6Test)
BuildRequires:  cmake(Qt6Network)
BuildRequires:  cmake(Qt6Concurrent)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6WebView)
BuildRequires:  cmake(KF6Kirigami)
BuildRequires:  cmake(KF6CoreAddons)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6Crash)
BuildRequires:  cmake(KF6DBusAddons)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6Archive)
BuildRequires:  cmake(KF6XmlGui)
BuildRequires:  cmake(KF6KIO)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(KF6IdleTime)
BuildRequires:  cmake(KF6Notifications)
BuildRequires:  cmake(KF6Purpose)
BuildRequires:  cmake(KF6Auth)
BuildRequires:  cmake(KF6StatusNotifierItem)
BuildRequires:  cmake(KF6IconThemes)
BuildRequires:  cmake(KF6Attica)
BuildRequires:  cmake(KF6NewStuff)
BuildRequires:  cmake(KF6KirigamiAddons)
BuildRequires:  cmake(KF6UserFeedback)
BuildRequires:  cmake(QCoro6)
BuildRequires:  cmake(KF6ItemModels)
BuildRequires:  cmake(packagekitqt6)
BuildRequires:  cmake(AppStreamQt)
BuildRequires:  pkgconfig(flatpak)
BuildRequires:  pkgconfig(fwupd)
BuildRequires:  pkgconfig(libmarkdown)

# RUNTIME in tools/build-mageia.sh, with the reasons written there: the
# Discover of Mageia brings the services (PackageKit, Flatpak, fwupd) and
# the Software Update page of System Settings, whose settings Emporium
# follows, and keeps the "appstream:" and "flatpak+https:" links; the
# carousel of screenshots uses the graphical effects of qt5compat6; without
# libdnf5-plugin-appstream no application of the repositories is listed.
Requires:       discover
Requires:       qt5compat6
Requires:       libdnf5-plugin-appstream

# The QML modules the interface imports, and the style of its controls: rpm
# finds the libraries the programs are linked with, not these. Measured in
# mageia:10: the "import" lines of the QML files, and "rpm -qf" of the
# directory of each module (docs/internal/STATE.md, "Lot 15 (RPM)").
Requires:       qtdeclarative6
Requires:       qtwebview6
Requires:       qqc2-desktop-style
Requires:       kirigami
Requires:       kirigami-addons
Requires:       kitemmodels
Requires:       kcmutils
Requires:       kconfig
Requires:       kcoreaddons
Requires:       kuserfeedback
Requires:       purpose

%description
Emporium is a software center for Mageia 10 with Plasma 6: a new
interface on top of the engine of KDE Discover, for the packages of Mageia
(PackageKit with dnf5) and for Flatpak.

It is installed next to the Discover of Mageia and changes nothing in it:
its files are in a directory of its own, %{emporium_prefix}.

%package polkit-keep
Summary:        Keep the administrator password for one hour (optional polkit setting)
Group:          System/Configuration
License:        CC0-1.0
BuildArch:      noarch
# The key ExpirationSeconds of polkitd.conf: polkit 127
Requires:       polkit >= 127
Requires(post): systemd
Requires(postun): systemd

%description polkit-keep
Optional, and never installed with Emporium unless asked for. polkit
forgets after 5 minutes the password typed to install or remove software;
with this package it remembers it for one hour.

To know before installing it:
- the hour holds for every action polkit keeps, from any program: on
  Mageia 10, installing and removing an RPM, changing the repositories,
  Flatpak for the whole computer, firmware updates;
- during that hour, whoever sits at the open session, or any program that
  can act on its windows, installs and removes without a question;
- after a password typed to remove, installing is free too.

Nothing is written to /etc: at each start of the system a link is made,
/run/polkit-1/polkitd.conf, to the file of this package,
%{keep_dir}/polkitd.conf.
A file /etc/polkit-1/polkitd.conf of the administrator that sets
ExpirationSeconds is read first and wins. Removing the package puts the
5 minutes back.

%prep
%autosetup -n %{name}-%{version}

%build
%set_build_flags
# As tools/build-mageia.sh: no settings module and no notifier (the ones of
# the distribution stay in charge), no tests
cmake -S . -B rpm-build -G Ninja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX=%{emporium_prefix} \
    -DBUILD_TESTING=OFF
cmake --build rpm-build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install rpm-build

# The launcher: the program itself, which needs no environment
install -d %{buildroot}%{_bindir}
ln -s ../%{_lib}/emporium/bin/emporium %{buildroot}%{_bindir}/emporium

# What the desktop must see goes to the system directories. The two other
# desktop files (the "appstream:" and "flatpak+https:" links) stay in the
# prefix, where the desktop does not look: Discover keeps those links.
install -d %{buildroot}%{_datadir}/applications %{buildroot}%{_datadir}/metainfo %{buildroot}%{_iconsdir}/hicolor/scalable/apps
mv %{buildroot}%{emporium_prefix}/share/applications/io.github.vertours.Emporium.desktop %{buildroot}%{_datadir}/applications/
mv %{buildroot}%{emporium_prefix}/share/metainfo/io.github.vertours.Emporium.metainfo.xml %{buildroot}%{_datadir}/metainfo/
mv %{buildroot}%{emporium_prefix}/share/icons/hicolor/scalable/apps/io.github.vertours.Emporium.svg %{buildroot}%{_iconsdir}/hicolor/scalable/apps/
# Discover also keeps the files it opens (RPM packages, Flatpak files): with
# its list of types, the launcher of Emporium became the first choice for
# them (measured with xdg-mime, docs/internal/STATE.md). "emporium FILE"
# still opens one.
desktop-file-edit --remove-key=MimeType %{buildroot}%{_datadir}/applications/io.github.vertours.Emporium.desktop

# The licences and the documents, in the prefix
install -d %{buildroot}%{emporium_prefix}/share/licenses %{buildroot}%{emporium_prefix}/share/doc
install -m 644 COPYING LICENSES/*.txt %{buildroot}%{emporium_prefix}/share/licenses/
install -m 644 README.md CHANGELOG.md docs/PRIVACY.md docs/POLKIT.md %{buildroot}%{emporium_prefix}/share/doc/

# The catalogues, each marked with its language, and their directories
%find_lang %{name} --all-name
find %{buildroot}%{emporium_prefix}/share/locale -type d | sed 's|^%{buildroot}|%%dir |' >> %{name}.lang

# The optional package
install -D -m 644 packaging/rpm/polkit-keep/polkitd.conf %{buildroot}%{keep_dir}/polkitd.conf
install -D -m 644 packaging/rpm/polkit-keep/tmpfiles.conf %{buildroot}%{_tmpfilesdir}/emporium-polkit-keep.conf

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/io.github.vertours.Emporium.desktop
# The link made at each start names the file this package installs
grep -q -x -F 'L /run/polkit-1/polkitd.conf - - - - %{keep_dir}/polkitd.conf' %{buildroot}%{_tmpfilesdir}/emporium-polkit-keep.conf

%post polkit-keep
# Makes the link now ("L" never replaces an existing file), then lets
# polkitd read the setting: on a reload, which keeps what it has authorised
# in every session (a restart forgets it)
%tmpfiles_create emporium-polkit-keep.conf
systemctl try-reload-or-restart polkit.service > /dev/null 2>&1 || :

%postun polkit-keep
# Only when the package is removed, not when it is updated. The link is
# removed only if it is ours: a file of the administrator stays. A restart
# here, not a reload: without a file that has the key, polkitd keeps the
# last value it read, and one hour would last until the next start.
if [ "$1" = 0 ]; then
    if [ "$(readlink /run/polkit-1/polkitd.conf 2> /dev/null)" = "%{keep_dir}/polkitd.conf" ]; then
        rm -f /run/polkit-1/polkitd.conf
    fi
    systemctl try-restart polkit.service > /dev/null 2>&1 || :
fi

%files -f %{name}.lang
%{_bindir}/emporium
%dir %{emporium_prefix}
%{emporium_prefix}/bin
%{emporium_prefix}/%{_lib}
%dir %{emporium_prefix}/share
%{emporium_prefix}/share/applications
%{emporium_prefix}/share/emporium
%{emporium_prefix}/share/icons
%{emporium_prefix}/share/knotifications6
%{emporium_prefix}/share/kxmlgui5
%{emporium_prefix}/share/libdiscover
%{emporium_prefix}/share/metainfo
%{emporium_prefix}/share/qlogging-categories6
%license %{emporium_prefix}/share/licenses
%doc %{emporium_prefix}/share/doc
%{_datadir}/applications/io.github.vertours.Emporium.desktop
%{_datadir}/metainfo/io.github.vertours.Emporium.metainfo.xml
%{_iconsdir}/hicolor/scalable/apps/io.github.vertours.Emporium.svg

%files polkit-keep
%dir %{keep_dir}
%{keep_dir}/polkitd.conf
%{_tmpfilesdir}/emporium-polkit-keep.conf

%changelog
* Wed Dec 23 2026 VertOurs <VertOurs@users.noreply.github.com> 1.0.1-1.mga10
- In preparation (Main after emporium-v1.0.0)

* Wed Dec 23 2026 VertOurs <VertOurs@users.noreply.github.com> 1.0.0-1.mga10
- Version 1.0.0, the first with a tag (emporium-v1.0.0); what it is and what
  it changes: CHANGELOG.md, in the documents of the package

* Mon Dec 21 2026 VertOurs <VertOurs@users.noreply.github.com> 0.11.0-1.mga10
- First package: Emporium in a prefix of its own, next to the Discover of
  Mageia; emporium-polkit-keep, optional
