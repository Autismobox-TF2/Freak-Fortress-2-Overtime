/*
	Shows the "worldmodel" of a weapon in first person too

	In first person, the player's own game draws the model of the item in the hands, whatever model the weapon has.
	So this hides that one and puts the custom model in the hands as a wearable, for as long as the weapon is out.
*/

#pragma semicolon 1
#pragma newdecls required

#define EF_BONEMERGE			(1 << 0)
#define EF_BONEMERGE_FASTCULL	(1 << 7)

static int ModelRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static int WeaponRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};	// The weapon whose normal model is hidden
static StringMap ModelFits;	// If a model has a bone that the hands have too

void FirstPerson_WeaponSwitch(int client)
{
	RequestFrame(Frame_Update, GetClientUserId(client));	// After the boss got all of its weapons and cosmetics
}

void FirstPerson_PlayerRunCmdPost(int client)
{
	if(ModelRef[client] == INVALID_ENT_REFERENCE)
		return;
	
	int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
	int entity = EntRefToEntIndex(ModelRef[client]);
	if(weapon == -1 || entity == INVALID_ENT_REFERENCE || GetEntPropEnt(weapon, Prop_Send, "m_hExtraWearableViewModel") != entity)
		return;
	
	// The game shows all normal weapons again after a taunt
	if(!GetEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt"))
		SetEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt", true);
}

void FirstPerson_PluginEnd()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			RemoveModel(client);
	}
}

static void Frame_Update(int userid)
{
	int client = GetClientOfUserId(userid);
	if(!client || !IsClientInGame(client))
		return;
	
	RemoveModel(client);
	if(!IsPlayerAlive(client))
		return;
	
	int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
	if(weapon == -1)
		return;
	
	int index = GetCustomModel(weapon);
	if(!index || !HandsHoldWeapon(client) || !FitsInHands(index))
		return;
	
	int entity = CreateEntityByName("tf_wearable_vm");
	if(entity == -1)
		return;
	
	// Some items have an extra model in first person, which belongs to their normal model
	int extra = GetEntPropEnt(weapon, Prop_Send, "m_hExtraWearableViewModel");
	if(extra != -1)
		TF2Tools_RemoveWearable(client, extra);
	
	SetEntProp(entity, Prop_Send, "m_nModelIndex", index);
	SetEntProp(entity, Prop_Send, "m_fEffects", EF_BONEMERGE|EF_BONEMERGE_FASTCULL);
	SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", client);
	DispatchSpawn(entity);
	SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
	TF2U_EquipPlayerWearable(client, entity);
	
	int skin = GetEntProp(weapon, Prop_Send, "m_nSkin");
	if(skin > 0)
		SetEntProp(entity, Prop_Send, "m_nSkin", skin);
	
	int red, green, blue, alpha;
	GetEntityRenderColor(weapon, red, green, blue, alpha);
	SetEntityRenderMode(entity, GetEntityRenderMode(weapon));
	SetEntityRenderColor(entity, red, green, blue, alpha);
	
	// The game removes this one together with the weapon
	SetEntPropEnt(weapon, Prop_Send, "m_hExtraWearableViewModel", entity);
	ModelRef[client] = EntIndexToEntRef(entity);
	WeaponRef[client] = EntIndexToEntRef(weapon);
	
	// Hides the normal model in first person, but not the hands
	SetEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt", true);
}

static void RemoveModel(int client)
{
	int entity = EntRefToEntIndex(ModelRef[client]);
	ModelRef[client] = INVALID_ENT_REFERENCE;
	if(entity != INVALID_ENT_REFERENCE)
		TF2Tools_RemoveWearable(client, entity);
	
	int weapon = EntRefToEntIndex(WeaponRef[client]);
	WeaponRef[client] = INVALID_ENT_REFERENCE;
	if(weapon != INVALID_ENT_REFERENCE)
		SetEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt", false);
}

// The model that TF2Items_CreateFromStruct gave a weapon, or 0
static int GetCustomModel(int weapon)
{
	if(!HasEntProp(weapon, Prop_Send, "m_iWorldModelIndex") || !HasEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt"))
		return 0;
	
	int index = GetEntProp(weapon, Prop_Send, "m_iWorldModelIndex");
	for(int i; i < 4; i++)
	{
		if(GetEntProp(weapon, Prop_Send, "m_nModelIndexOverrides", _, i) != index)
			return 0;
	}
	return index;
}

// Old first-person models have the hands and the weapon in one, so there the normal weapon can't be hidden
static bool HandsHoldWeapon(int client)
{
	int viewmodel = GetEntPropEnt(client, Prop_Send, "m_hViewModel");
	if(viewmodel == -1)
		return false;
	
	char model[PLATFORM_MAX_PATH];
	GetEntPropString(viewmodel, Prop_Data, "m_ModelName", model, sizeof(model));
	return model[0] && StrContains(model, "/v_", false) == -1;
}

static bool FitsInHands(int index)
{
	char model[PLATFORM_MAX_PATH];
	int table = FindStringTable("modelprecache");
	if(table == INVALID_STRING_TABLE || !ReadStringTable(table, index, model, sizeof(model)))
		return false;
	
	if(!ModelFits)
		ModelFits = new StringMap();
	
	bool fits;
	if(!ModelFits.GetValue(model, fits))
	{
		fits = HasHandBone(model);
		ModelFits.SetValue(model, fits);
	}
	return fits;
}

// Without such a bone, the model would be at the eyes instead of in the hands.
// The offsets are those of studiohdr_t and mstudiobone_t in Valve's studio.h
static bool HasHandBone(const char[] model)
{
	File file = OpenFile(model, "rb", true);
	if(!file)
		return false;
	
	bool found;
	int count, start;
	file.Seek(156, SEEK_SET);
	file.ReadInt32(count);
	file.ReadInt32(start);
	
	for(int i; i < count && i < 128 && !found; i++)
	{
		int bone = start + i * 216;
		int offset;
		char name[64];
		if(!file.Seek(bone, SEEK_SET) || !file.ReadInt32(offset) || !file.Seek(bone + offset, SEEK_SET) || file.ReadString(name, sizeof(name)) < 1)
			break;
		
		found = !StrContains(name, "weapon_bone", false) || !StrContains(name, "vm_weapon_bone", false) || !StrContains(name, "bip_hand", false);
	}
	
	delete file;
	return found;
}
