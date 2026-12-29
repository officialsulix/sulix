# Built by scripts/build-rpms.sh, which prepares the files in its payload folder.
#
# sulix-release takes the place of Fedora's fedora-release packages, so a Fedora
# update cannot change the name back. Its version is Fedora's number, because
# dnf uses it to find the matching repositories; the SuliX version is the release.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
%global fedora_version 45

Name:           sulix
Version:        %{sulix_version}
Release:        1
Summary:        SuliX system files
License:        GPL-3.0-or-later AND CC-BY-SA-4.0 AND MIT
URL:            https://github.com/officialsulix/sulix
BuildArch:      noarch

%description
Name, look and welcome window of SuliX.

%package -n sulix-release
Version:        %{fedora_version}
Release:        %{sulix_version}
Summary:        SuliX name, version and update channel
AutoReqProv:    no
Requires:       fedora-repos(%{fedora_version})
Requires:       redhat-systemd-presets
Requires:       redhat-systemd-presets-desktop
Provides:       system-release
Provides:       system-release(%{fedora_version})
Provides:       rpm_macro(dist)
Provides:       rpm_macro(fedora)
%{lua:
for _, name in ipairs({"", "-common", "-variant", "-cosmic", "-identity", "-identity-cosmic"}) do
  print("Provides: fedora-release" .. name .. " = 45-1000\n")
  print("Obsoletes: fedora-release" .. name .. " < 45-1000\n")
end}

%description -n sulix-release
Tells programs that this system is SuliX, and where its updates are.

%package -n sulix-desktop
Version:        %{sulix_version}
Release:        1
Summary:        SuliX look, boot screens and welcome window
AutoReqProv:    no
Requires:       sulix-release
Requires:       bash
Requires:       cosmic-session
Requires:       fastfetch
Requires:       flatpak
Requires:       gtk4
Requires:       libadwaita
Requires:       plymouth-plugin-two-step
Requires:       python3-gobject
Requires:       rsms-inter-fonts

%description -n sulix-desktop
Wallpapers, icons, colours, boot screens and the welcome window of SuliX.

%install
cp -a %{payload}/release/. %{payload}/desktop/. %{buildroot}/

%post -n sulix-desktop
/usr/libexec/sulix/apply-defaults
# Only on the first install: afterwards these two belong to the owner of the computer.
if [ "$1" -eq 1 ]; then
  cp --no-preserve=mode,ownership /usr/share/sulix/defaults/etc/plymouth/plymouthd.conf /etc/plymouth/plymouthd.conf
  if ! grep -q '^alias fastfetch=' /etc/skel/.bashrc; then
    cat /usr/share/sulix/bashrc >> /etc/skel/.bashrc
  fi
fi

# An update of COSMIC writes its own defaults again. Put SuliX's back after it.
%transfiletriggerin -n sulix-desktop -- /usr/share/cosmic
/usr/libexec/sulix/apply-defaults

%files -n sulix-release -f %{payload}/release.files
%defattr(0644,root,root,0755)

%files -n sulix-desktop -f %{payload}/desktop.files
%defattr(0644,root,root,0755)
