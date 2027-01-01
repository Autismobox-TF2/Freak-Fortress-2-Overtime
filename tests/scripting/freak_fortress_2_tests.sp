/*
	The core plugin together with its tests, see tests/README.md. Never put this on a server where people play:
	it starts the tests by itself and stops the server when it is done.

	It is installed as freak_fortress_2.smx. Because it contains the whole core, a test can use every function and
	variable of the core that isn't static, and the ability plugins can't tell the difference.
*/

#include "freak_fortress_2.sp"

#include "tests/harness.sp"
#include "tests/formulas.sp"
#include "tests/configs.sp"
#include "tests/helpers.sp"
#include "tests/server.sp"
#include "tests/rounds.sp"
#include "tests/rounds_all.sp"	// tests/run.py makes this one, with every file in tests/rounds/

static bool Started;
static bool Done;
static int Frames;

// The core doesn't use this forward
public void OnGameFrame()
{
	if(!Started)
	{
		// Every plugin has had the time to load and to start on this map. The time of the game stands still without players
		if(++Frames < 300)
			return;
		
		Started = true;
		Server_Run();
		Formulas_Run();
		Configs_Run();
		Helpers_Run();
		Rounds_Start();
		return;
	}
	
	if(Done || Rounds_Frame())
		return;
	
	Done = true;
	Test_Write("DONE core");
	
	// The last test is in ff2_test_abilities.sp, which stops the server: the other plugins without this one
	ServerCommand("sm plugins unload freak_fortress_2");
}
