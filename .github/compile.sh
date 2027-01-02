# Compiles the core and every ability plugin in the folder, so a new plugin needs no line of its own.
# Puts them in plugins/, next to the source. Run it from addons/sourcemod/scripting
mkdir -p plugins
for file in freak_fortress_2.sp ff2r_*.sp; do
	spcomp -E -O2 -v2 -i "include" -o "plugins/${file%.sp}.smx" "$file" || exit 1
done
