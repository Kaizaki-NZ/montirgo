#!/usr/bin/env bash
# Membuat kunci penanda tangan APK rilis (sekali saja per komputer/proyek):
#   bash tool/buat_kunci_rilis.sh
#
# Hasilnya android/montirgo-rilis.jks dan android/key.properties, keduanya ada
# di .gitignore. CADANGKAN keduanya di tempat aman: tanpa kunci yang sama,
# aplikasi yang sudah terpasang tidak bisa diperbarui.
set -euo pipefail
cd "$(dirname "$0")/../android"

if [ -e key.properties ] || [ -e montirgo-rilis.jks ]; then
  echo "Kunci rilis sudah ada. Tidak ada yang diubah."
  exit 0
fi

keytool=$(command -v keytool || true)
[ -n "$keytool" ] || keytool="/c/Program Files/Android/Android Studio/jbr/bin/keytool.exe"

# Sandi acak, tidak pernah ditampilkan.
SANDI=$(openssl rand -hex 24)
export SANDI
"$keytool" -genkeypair -keystore montirgo-rilis.jks -alias montirgo \
  -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=MontirGo" \
  -storepass:env SANDI -keypass:env SANDI 2>/dev/null

umask 077
cat > key.properties <<ISI
storeFile=montirgo-rilis.jks
storePassword=$SANDI
keyAlias=montirgo
keyPassword=$SANDI
ISI
echo "Kunci rilis dibuat: android/montirgo-rilis.jks dan android/key.properties."
echo "Cadangkan keduanya, dan jangan pernah di-commit."
