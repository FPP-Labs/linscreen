Name:           linscreen
Version:        1.1.1
Release:        1%{?dist}
Summary:        Area screenshot tool with built-in editor for Wayland and X11

License:        MIT
URL:            https://github.com/FPP-Labs/linscreen
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildArch:      noarch

BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  python3-devel
BuildRequires:  python3-pyqt6

Requires:       hicolor-icon-theme
Requires:       python3-pyqt6

Recommends:     grim
Recommends:     slurp
Recommends:     wl-clipboard
Recommends:     xdg-desktop-portal

Suggests:       gnome-screenshot
Suggests:       maim
Suggests:       scrot
Suggests:       spectacle

%description
LinScreen sits in the system tray, captures area screenshots on a hotkey,
copies them to the clipboard, and saves them to ~/Pictures/LinScreen/.
It includes a minimalist full-screen editor (blur, mosaic, blackout,
drawing, highlighting, frames, and arrows) and automatically writes key
bindings into Hyprland, Sway, i3, and Niri configuration files.

%prep
%autosetup -n %{name}-%{version}
%py3_shebang_fix linscreen.py

%build
# Pure Python script; nothing to compile.

%install
install -Dpm 0755 linscreen.py %{buildroot}%{_bindir}/%{name}
install -Dpm 0644 linscreen.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
install -Dpm 0644 linscreen.png %{buildroot}%{_datadir}/icons/hicolor/256x256/apps/%{name}.png
install -Dpm 0644 io.github.fpp_labs.linscreen.metainfo.xml %{buildroot}%{_metainfodir}/io.github.fpp_labs.linscreen.metainfo.xml
install -Dpm 0644 linscreen.1 %{buildroot}%{_mandir}/man1/%{name}.1

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/%{name}.desktop
appstream-util validate-relax --nonet %{buildroot}%{_metainfodir}/io.github.fpp_labs.linscreen.metainfo.xml
QT_QPA_PLATFORM=offscreen %{python3} -m unittest discover -s tests -v

%files
%license LICENSE
%doc README.md CHANGELOG.md
%{_bindir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/256x256/apps/%{name}.png
%{_metainfodir}/io.github.fpp_labs.linscreen.metainfo.xml
%{_mandir}/man1/%{name}.1*

%changelog
* Thu Dec 10 2026 FPP <fpp@fpplab.space> - 1.1.1-1
- Add AppStream metainfo file, manual page, and SPDX license header
- Drop redundant python3 >= 3.10 requirement and use %%py3_shebang_fix

* Wed Dec 09 2026 FPP <fpphub@proton.me> - 1.1.0-1
- Initial Fedora package for LinScreen 1.1.0
