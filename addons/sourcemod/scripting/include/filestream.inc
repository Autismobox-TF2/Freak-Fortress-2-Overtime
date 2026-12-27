#if defined _filestream_included
	#endinput
#endif
#define _filestream_included

/*
	Sends files to players while they play, so they don't have to download them while joining.

	Files belong to a set, such as everything of one boss. Add them again after every map change, then say which
	sets are needed with FileStream_SetLevel. That can change at any moment.
*/

enum
{
	FileStream_Later = 0,	// Sent when there's nothing else to do
	FileStream_Soon,		// Probably needed in the next minutes
	FileStream_Now,			// Needed now, breaks off anything less urgent
	FileStream_Always		// Needed for the game itself, goes before everything
};

/**
 * Adds a file to a set. When streaming doesn't work, this puts the file in the normal download list.
 *
 * @param set			Name of the set
 * @param file			File such as "models/example.mdl"
 */
native void FileStream_AddFile(const char[] set, const char[] file);

/**
 * Sets how urgent a set is, for one player or for everyone.
 *
 * @param set			Name of the set
 * @param level			FileStream_ value
 * @param client		Player, 0 for everyone
 */
native void FileStream_SetLevel(const char[] set, int level, int client = 0);

/**
 * Whether a player has a set.
 *
 * @param client		Player
 * @param set			Name of the set
 * @param sounds		Also look at the sounds
 *
 * @return				True if everything is there, or the set doesn't exist
 */
native bool FileStream_HasSet(int client, const char[] set, bool sounds = false);

/**
 * Whether a player has a file.
 *
 * @param client		Player
 * @param file			File such as "sound/example.mp3"
 *
 * @return				True if it is there, or the file was never added
 */
native bool FileStream_HasFile(int client, const char[] file);

/**
 * Whether files are sent during play. If not, players get them with the normal download list.
 */
native bool FileStream_Works();

/**
 * Gives a player a model. Everyone who doesn't have the files yet sees the normal model of the class.
 * Use this in place of SetCustomModelWithClassAnimations, and again after the player spawned.
 *
 * @param client		Player who gets the model
 * @param set			Name of the set with the files of the model
 * @param model			Model, empty to take it away
 */
native void FileStream_SetPlayerModel(int client, const char[] set, const char[] model);

/**
 * Shows another model of an entity to everyone who doesn't have the files yet.
 *
 * @param entity		Entity that uses a model of the set
 * @param set			Name of the set with the files of the model
 * @param model			Model that comes with TF2, shown until then
 */
native void FileStream_SetEntityStandIn(int entity, const char[] set, const char[] model);

/**
 * Whether anyone sees a stand-in now. Then "vision opt in flags" and m_nModelIndexOverrides belong to FileStream.
 */
native bool FileStream_StandInsShown();

/**
 * A player has all models and materials of a set, or also all sounds.
 */
forward void FileStream_OnSetReady(int client, const char[] set, bool sounds);

/**
 * Streaming stopped or started working.
 */
forward void FileStream_OnWorksChanged(bool works);

public SharedPlugin __pl_filestream =
{
	name = "filestream",
	file = "filestream.smx",
	#if defined REQUIRE_PLUGIN
	required = 1,
	#else
	required = 0,
	#endif
};

#if !defined REQUIRE_PLUGIN
public void __pl_filestream_SetNTVOptional()
{
	MarkNativeAsOptional("FileStream_AddFile");
	MarkNativeAsOptional("FileStream_SetLevel");
	MarkNativeAsOptional("FileStream_HasSet");
	MarkNativeAsOptional("FileStream_HasFile");
	MarkNativeAsOptional("FileStream_Works");
	MarkNativeAsOptional("FileStream_SetPlayerModel");
	MarkNativeAsOptional("FileStream_SetEntityStandIn");
	MarkNativeAsOptional("FileStream_StandInsShown");
}
#endif
