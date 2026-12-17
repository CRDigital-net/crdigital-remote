#!/usr/bin/env bash
# Macht aus dem gebauten rustdesk-*.deb das Paket "crdigitalremote".
# Der Client leitet Dienst-, Prozess- und Konfigurationsnamen aus dem App-Namen ab
# (crdigitalremote); das Paket muss deshalb dieselben Namen tragen.
#
# Aufruf:  crd-rebrand-deb.sh <eingabe.deb> <ausgabe.deb>
set -euo pipefail
IN="${1:?Eingabe-.deb fehlt}"; OUT="${2:?Ausgabe-.deb fehlt}"
OLD=rustdesk; NEW=crdigitalremote; TITLE="CRDigital Remote"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT

dpkg-deb -R "$IN" "$W/p"
cd "$W/p"

# Verzeichnisse und Dateien umbenennen (librustdesk.so bleibt: die Anwendung lädt sie unter diesem Namen)
mv "usr/share/$OLD" "usr/share/$NEW"
mv "usr/share/$NEW/$OLD" "usr/share/$NEW/$NEW"
mv "usr/share/$NEW/files/systemd/$OLD.service" "usr/share/$NEW/files/systemd/$NEW.service"
mv "usr/share/icons/hicolor/256x256/apps/$OLD.png" "usr/share/icons/hicolor/256x256/apps/$NEW.png"
mv "usr/share/icons/hicolor/scalable/apps/$OLD.svg" "usr/share/icons/hicolor/scalable/apps/$NEW.svg"
mv "usr/share/applications/$OLD.desktop" "usr/share/applications/$NEW.desktop"
mv "usr/share/applications/$OLD-link.desktop" "usr/share/applications/$NEW-link.desktop"
rm -f "usr/bin/$OLD"

# Namen in Startern, Dienst und Paketskripten
sed -i "s/$OLD/$NEW/g" "usr/share/applications/$NEW.desktop" "usr/share/applications/$NEW-link.desktop" \
  "usr/share/$NEW/files/systemd/$NEW.service"
for f in DEBIAN/preinst DEBIAN/postinst DEBIAN/prerm DEBIAN/postrm; do [ -f "$f" ] && sed -i "s/$OLD/$NEW/g" "$f"; done
sed -i "s/^Name=.*/Name=$TITLE/; s/^GenericName=.*/GenericName=Fernwartung/; s/^Comment=.*/Comment=Fernwartung von CRDigital/" \
  "usr/share/applications/$NEW.desktop" "usr/share/applications/$NEW-link.desktop"
sed -i "s/^Description=.*/Description=$TITLE/" "usr/share/$NEW/files/systemd/$NEW.service"

# Paketangaben; das Original darf nicht parallel installiert sein (gleiche Ports)
sed -i "s/^Package: .*/Package: $NEW/; s/^Maintainer: .*/Maintainer: CRDigital <support@cr-digital.net>/; \
s|^Homepage: .*|Homepage: https://cr-digital.net/support/fernwartung/|; \
s/^Description: .*/Description: $TITLE - Fernwartung von CRDigital (basiert auf RustDesk, AGPL-3.0)/" DEBIAN/control
grep -q '^Conflicts:' DEBIAN/control || sed -i "/^Description:/i Conflicts: $OLD" DEBIAN/control

# Prüfsummen neu
( find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum ) > DEBIAN/md5sums
chmod 0755 DEBIAN/preinst DEBIAN/postinst DEBIAN/prerm DEBIAN/postrm 2>/dev/null || true

# Es darf nichts Altes übrig sein
left="$(grep -rIl "$OLD" DEBIAN usr/share/applications "usr/share/$NEW/files" | grep -v "md5sums\|DEBIAN/control" || true)"
left="$left$(find . -name "*$OLD*" ! -name "lib$OLD.so" | head -5)"
[ -z "$left" ] || { echo "FEHLER: alte Namen übrig:"; echo "$left"; exit 1; }

cd - >/dev/null
dpkg-deb --root-owner-group -b "$W/p" "$OUT"
dpkg-deb -I "$OUT" | sed -n '/Package:/,$p'
