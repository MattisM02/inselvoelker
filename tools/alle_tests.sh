#!/usr/bin/env sh
# Alle Testreihen (Details: tools/alle_tests.py, docs/tests.md). Beispiele:
#   tools/alle_tests.sh               alle Reihen, 3 zugleich
#   tools/alle_tests.sh --schnell     rasche Reihen für jeden PR
#   tools/alle_tests.sh -j 6 --nur=logik,save
cd "$(dirname "$0")/.." || exit 2
for py in python3 python py; do
	if command -v "$py" >/dev/null 2>&1 && "$py" -c "import sys; sys.exit(sys.version_info < (3, 8))" >/dev/null 2>&1; then
		exec "$py" tools/alle_tests.py "$@"
	fi
done
echo "Python 3.8 oder neuer fehlt." >&2
exit 2
