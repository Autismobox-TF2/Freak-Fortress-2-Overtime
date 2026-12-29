/*
	What both test plugins use to check something and to write down the result

	void Test_Run(const char[] name, Function func)
	void Check(bool passed, const char[] text, any ...)
	void CheckInt(int found, int expected, const char[] text, any ...)
	void CheckFloat(float found, float expected, const char[] text, any ...)
	void CheckString(const char[] found, const char[] expected, const char[] text, any ...)

	The text says what was checked. It only shows up when the check fails.
*/

#pragma semicolon 1
#pragma newdecls required

#define FILE_RESULTS	"logs/ff2_tests.log"

static char TestName[128];
static int TestChecks;
static int TestFailures;

// One line per result, which tests/run.py reads
void Test_Write(const char[] format, any ...)
{
	char buffer[1024];
	VFormat(buffer, sizeof(buffer), format, 2);
	PrintToServer("[TEST] %s", buffer);
	
	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), FILE_RESULTS);
	File file = OpenFile(path, "a");
	if(file)
	{
		file.WriteLine("%s", buffer);
		delete file;
	}
}

void Test_Begin(const char[] name)
{
	strcopy(TestName, sizeof(TestName), name);
	TestChecks = 0;
	TestFailures = 0;
}

void Test_End()
{
	if(!TestChecks)
		Check(false, "nothing was checked");
	
	if(!TestFailures)
		Test_Write("PASS %s", TestName);
}

// An error in the function ends only this test
void Test_Run(const char[] name, Function func)
{
	Test_Begin(name);
	
	Call_StartFunction(null, func);
	if(Call_Finish() != SP_ERROR_NONE)
		Check(false, "stopped with an error, see the error log");
	
	Test_End();
}

void Check(bool passed, const char[] text, any ...)
{
	TestChecks++;
	if(passed)
		return;
	
	char buffer[512];
	VFormat(buffer, sizeof(buffer), text, 3);
	TestFailures++;
	Test_Write("FAIL %s: %s", TestName, buffer);
}

stock void CheckInt(int found, int expected, const char[] text, any ...)
{
	char buffer[512];
	VFormat(buffer, sizeof(buffer), text, 4);
	Check(found == expected, "%s: expected %d, found %d", buffer, expected, found);
}

// Passes when the difference is less than a thousandth, or a millionth of a big number
stock void CheckFloat(float found, float expected, const char[] text, any ...)
{
	char buffer[512];
	VFormat(buffer, sizeof(buffer), text, 4);
	
	float margin = FloatAbs(expected) * 0.000001;
	if(margin < 0.001)
		margin = 0.001;
	
	Check(FloatAbs(found - expected) <= margin, "%s: expected %f, found %f", buffer, expected, found);
}

stock void CheckString(const char[] found, const char[] expected, const char[] text, any ...)
{
	char buffer[512];
	VFormat(buffer, sizeof(buffer), text, 4);
	Check(StrEqual(found, expected), "%s: expected '%s', found '%s'", buffer, expected, found);
}
