# Epic Scout Package
mkdir -p Epic-Scout/addons/sourcemod/configs/freak_fortress_2
mkdir -p Epic-Scout/addons/sourcemod/plugins
cp -r custom/epic_scout/models Epic-Scout
cp -r custom/epic_scout/materials Epic-Scout
cp -r custom/epic_scout/sound Epic-Scout
cp addons/sourcemod/configs/freak_fortress_2/non-default/epicscout.cfg Epic-Scout/addons/sourcemod/configs/freak_fortress_2/epicscout.cfg
rm addons/sourcemod/configs/freak_fortress_2/non-default/epicscout.cfg

# Gray Mann Package
mkdir -p Gray-Mann/addons/sourcemod/configs/freak_fortress_2
mkdir -p Gray-Mann/addons/sourcemod/plugins
cp -r custom/gray_mann/models Gray-Mann
cp -r custom/gray_mann/materials Gray-Mann
cp -r custom/gray_mann/sound Gray-Mann
cp addons/sourcemod/configs/freak_fortress_2/non-default/graymann.cfg Gray-Mann/addons/sourcemod/configs/freak_fortress_2/graymann.cfg
rm addons/sourcemod/configs/freak_fortress_2/non-default/graymann.cfg

# Blitzkrieg Package
mkdir -p Blitzkrieg/addons/sourcemod/configs/freak_fortress_2
mkdir -p Blitzkrieg/addons/sourcemod/plugins
cp -r custom/blitzkrieg/models Blitzkrieg
cp -r custom/blitzkrieg/materials Blitzkrieg
cp -r custom/blitzkrieg/sound Blitzkrieg
cp addons/sourcemod/configs/freak_fortress_2/non-default/blitzkrieg.cfg Blitzkrieg/addons/sourcemod/configs/freak_fortress_2/blitzkrieg.cfg
rm addons/sourcemod/configs/freak_fortress_2/non-default/blitzkrieg.cfg

# Update for a server that already has FF2
mkdir -p Update-Existing-Server-Files/addons/sourcemod
cp -r addons/sourcemod/scripting/plugins Update-Existing-Server-Files/addons/sourcemod
cp -r addons/sourcemod/translations Update-Existing-Server-Files/addons/sourcemod
cp -r addons/sourcemod/gamedata Update-Existing-Server-Files/addons/sourcemod
cp -r scripts Update-Existing-Server-Files
# The data files hold the owner's own settings, so they get _new in their name instead of replacing those
mkdir -p Update-Existing-Server-Files/addons/sourcemod/data/freak_fortress_2
for file in addons/sourcemod/data/freak_fortress_2/*.cfg; do
	cp "$file" "Update-Existing-Server-Files/${file%.cfg}_new.cfg"
done

# Ability Plugins Package, for servers with Batfoxkid's version. It leaves out the plugins that come with that version
mkdir -p Ability-Plugins/addons/sourcemod/plugins
cp addons/sourcemod/scripting/plugins/ff2r_*_abilities.smx Ability-Plugins/addons/sourcemod/plugins
rm Ability-Plugins/addons/sourcemod/plugins/ff2r_default_abilities.smx
rm Ability-Plugins/addons/sourcemod/plugins/ff2r_menu_abilities.smx

# Everything for a new server
rmdir addons/sourcemod/configs/freak_fortress_2/non-default
mkdir -p New-Server-Files/addons/sourcemod
cp -r custom/ff2r_defaults/models New-Server-Files
cp -r custom/ff2r_defaults/materials New-Server-Files
cp -r custom/ff2r_defaults/sound New-Server-Files
cp -r addons/sourcemod/scripting/plugins New-Server-Files/addons/sourcemod
cp -r addons/sourcemod/translations New-Server-Files/addons/sourcemod
cp -r addons/sourcemod/gamedata New-Server-Files/addons/sourcemod
cp -r addons/sourcemod/data New-Server-Files/addons/sourcemod
cp -r addons/sourcemod/configs New-Server-Files/addons/sourcemod
cp -r scripts New-Server-Files