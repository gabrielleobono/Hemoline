#!/usr/bin/env bash
set -euo pipefail

FILE="lib/features/profile/presentation/screens/profile_screen.dart"

if [ ! -f "$FILE" ]; then
  echo "Erreur : lance ce script depuis la racine du projet VitalLink."
  exit 1
fi

python3 - <<'PY'
from pathlib import Path
p = Path("lib/features/profile/presentation/screens/profile_screen.dart")
s = p.read_text()
old = "if (staffApplication == null && user.role == 'citizen') ...["
new = "if (staffApplication == null && user?.role == 'citizen') ...["
if old not in s:
    if new in s:
        print("Correction déjà appliquée.")
    else:
        raise SystemExit("Ligne attendue introuvable : vérifie la version du fichier.")
else:
    p.write_text(s.replace(old, new, 1))
    print("Correction appliquée.")
PY

dart format "$FILE"
flutter analyze
flutter test
