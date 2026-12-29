/*
	Small functions of the core that only calculate or look something up
*/

#pragma semicolon 1
#pragma newdecls required

void Helpers_Run()
{
	Test_Run("helpers: limits", Helpers_Limits);
	Test_Run("helpers: damage goals", Helpers_DamageGoal);
	Test_Run("helpers: class names", Helpers_Classes);
	Test_Run("helpers: weapon slots", Helpers_WeaponSlots);
	Test_Run("helpers: weapons of a class", Helpers_ClassWeapons);
	Test_Run("helpers: players that aren't a boss", Helpers_NoBoss);
}

static void Helpers_Limits()
{
	CheckInt(Clamp(5, 1, 10), 5, "a value between the limits");
	CheckInt(Clamp(-5, 1, 10), 1, "a value below the lowest");
	CheckInt(Clamp(50, 1, 10), 10, "a value above the highest");
	
	// Despite their names, Min gives at least the limit and Max at most
	CheckInt(Min(2, 5), 5, "a value below the minimum");
	CheckInt(Min(8, 5), 8, "a value above the minimum");
	CheckInt(Max(2, 5), 2, "a value below the maximum");
	CheckInt(Max(8, 5), 5, "a value above the maximum");
}

static void Helpers_DamageGoal()
{
	CheckInt(DamageGoal(400, 399, 0), 0, "just too little damage");
	CheckInt(DamageGoal(400, 400, 0), 1, "exactly enough damage");
	CheckInt(DamageGoal(400, 1250, 0), 3, "three goals in one hit");
	CheckInt(DamageGoal(400, 799, 400), 0, "a goal that was counted before");
	CheckInt(DamageGoal(400, 810, 790), 1, "a small hit over a goal");
	CheckInt(DamageGoal(0, 5000, 0), 0, "no goal");
}

static void Helpers_Classes()
{
	Check(TF2Tools_GetClass("scout") == TFClass_Scout, "scout");
	Check(TF2Tools_GetClass("Soldier") == TFClass_Soldier, "Soldier");
	Check(TF2Tools_GetClass("demoman") == TFClass_DemoMan, "demoman");
	Check(TF2Tools_GetClass("heavy") == TFClass_Heavy, "heavy");
	Check(TF2Tools_GetClass("6") == TFClass_Heavy, "6");
	Check(TF2Tools_GetClass("spy") == TFClass_Spy, "spy");
	
	CheckFloat(GetDefaultClassSpeed(TFClass_Scout), 400.0, "speed of a Scout");
	CheckFloat(GetDefaultClassSpeed(TFClass_Heavy), 230.0, "speed of a Heavy");
	CheckFloat(GetDefaultClassSpeed(TFClass_Engineer), 300.0, "speed of an Engineer");
}

static void Slot(const char[] classname, int expected)
{
	CheckInt(TF2_GetClassnameSlot(classname), expected, "slot of %s", classname);
}

static void Helpers_WeaponSlots()
{
	Slot("tf_weapon_scattergun", TFWeaponSlot_Primary);
	Slot("tf_weapon_rocketlauncher_airstrike", TFWeaponSlot_Primary);
	Slot("tf_weapon_shotgun_primary", TFWeaponSlot_Primary);
	Slot("tf_weapon_shotgun_soldier", TFWeaponSlot_Secondary);
	Slot("tf_weapon_pipebomblauncher", TFWeaponSlot_Secondary);
	Slot("tf_weapon_medigun", TFWeaponSlot_Secondary);
	Slot("tf_weapon_sword", TFWeaponSlot_Melee);
	Slot("tf_weapon_knife", TFWeaponSlot_Melee);
	Slot("tf_weapon_revolver", TFWeaponSlot_Primary);
	Slot("tf_weapon_builder", TFWeaponSlot_PDA);
	Slot("tf_wearable", -1);
	Slot("prop_physics", -1);
	CheckInt(TF2_GetClassnameSlot("tf_weapon_revolver", true), TFWeaponSlot_Secondary, "slot of a revolver in the item list");
}

static void Weapon(TFClassType class, const char[] name, const char[] expected)
{
	char buffer[64];
	strcopy(buffer, sizeof(buffer), name);
	GetClassWeaponClassname(class, buffer, sizeof(buffer));
	CheckString(buffer, expected, "%s of class %d", name, class);
}

static void Helpers_ClassWeapons()
{
	Weapon(TFClass_Scout, "saxxy", "tf_weapon_bat");
	Weapon(TFClass_Soldier, "saxxy", "tf_weapon_shovel");
	Weapon(TFClass_Spy, "saxxy", "tf_weapon_knife");
	Weapon(TFClass_Heavy, "tf_weapon_shotgun", "tf_weapon_shotgun_hwg");
	Weapon(TFClass_Engineer, "tf_weapon_shotgun", "tf_weapon_shotgun_primary");
	Weapon(TFClass_Soldier, "tf_weapon_rocketlauncher", "tf_weapon_rocketlauncher");
}

static void Helpers_NoBoss()
{
	CheckInt(FindClientOfBossIndex(0), -1, "the first boss without a boss");
	CheckInt(FindClientOfBossIndex(-1), -1, "a boss index of -1");
	Check(!MultiBosses(), "there are several bosses without a boss");
}
