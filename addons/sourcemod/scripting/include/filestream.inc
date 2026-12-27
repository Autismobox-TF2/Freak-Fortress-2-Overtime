#if defined _filestream_included
	#endinput
#endif
#define _filestream_included

/*
	Sends files to players while they play, so they don't have to download them while joining.

	Files belong to a set, such as everything of one boss. Add them again after every map change, then say which
	sets are needed with FileStream_SetLevel. That can change at any moment.

	A model can be used at any moment too. Players who don't have it yet see a normal one of TF2 until then, and
	sounds that aren't there yet aren't played to them.
*/

enum
{
	FileStream_Later = 0,	// Sent when there's nothing else to do
	FileStream_Soon,		// Probably needed in the next minutes
	FileStream_Now,			// Needed now, breaks off anything less urgent
	FileStream_Always		// Needed for the game itself, goes before everything
};

/**
 * Adds a file to a set. When streaming doesn't work, or there are too many files or sets, this puts the file in the
 * normal download list.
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
 * Whether files are sent during play. If not, players get them with the normal download list. Every map this is
 * known from OnConfigsExecuted on, and false before that. Files can be added earlier.
 */
native bool FileStream_Works();

/**
 * Players who don't have the files of a model yet see a normal TF2 model, for which they get the attribute
 * "vision opt in flags". A plugin that uses this attribute too has to put the two together, here and in FileStream_OnVision.
 *
 * @param client		Player, 0 for any player
 *
 * @return				Flags that the player has to keep, 0 for none. The flag is 2, on Halloween and at a full moon 4
 */
native int FileStream_GetVision(int client = 0);

/**
 * A player has all models and materials of a set, or also all sounds.
 */
forward void FileStream_OnSetReady(int client, const char[] set, bool sounds);

/**
 * Streaming stopped or started working.
 */
forward void FileStream_OnWorksChanged(bool works);

/**
 * "vision opt in flags" of a player is about to be set. Add your own flags to it.
 */
forward void FileStream_OnVision(int client, int &flags);

/**
 * The first player is about to get the flag, or the last one just lost it. While it's used, its place in
 * m_nModelIndexOverrides belongs to File Stream. So when this comes with true, take your own models out of it.
 *
 * @param flag			2, on Halloween and at a full moon 4
 * @param used			Whether any player has it from now on
 */
forward void FileStream_OnVisionUsed(int flag, bool used);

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
	MarkNativeAsOptional("FileStream_GetVision");
}
#endif
