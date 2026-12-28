/*
	Formulas, such as "((800*n)^1.035)+1000" for the health of a boss
*/

#pragma semicolon 1
#pragma newdecls required

void Formulas_Run()
{
	Test_Run("formulas: numbers", Formulas_Numbers);
	Test_Run("formulas: order of operations", Formulas_Order);
	Test_Run("formulas: functions", Formulas_Functions);
	Test_Run("formulas: amount of players", Formulas_Players);
	Test_Run("formulas: random", Formulas_Random);
}

static void Expect(const char[] formula, float expected, float players = 0.0)
{
	CheckFloat(ParseExpr(formula, Formula_BasicValue, players), expected, "\"%s\" with %.0f players", formula, players);
}

static void Formulas_Numbers()
{
	Expect("", 0.0);
	Expect("0", 0.0);
	Expect("5", 5.0);
	Expect("0.25", 0.25);
	Expect(".5", 0.5);
	Expect("-3", -3.0);
	Expect("  12 ", 12.0);
	Expect("1000000", 1000000.0);
	Expect("pi", 3.141593);
	Expect("e", 2.718282);
}

static void Formulas_Order()
{
	Expect("1+2*3", 7.0);
	Expect("(1+2)*3", 9.0);
	Expect("[1+2]*3", 9.0);
	Expect("10-4-3", 3.0);
	Expect("100/10/2", 5.0);
	Expect("2*3^2", 18.0);
	Expect("10 - 2 * 3 + 4 / 2", 6.0);
	Expect("((2+3)*(4-1))^2", 225.0);
	Expect("4*-2", -8.0);
}

static void Formulas_Functions()
{
	Expect("floor(2.7)", 2.0);
	Expect("ceil(2.1)", 3.0);
	Expect("round(2.6)", 3.0);
	Expect("floor(7/2)*2", 6.0);
	Expect("fraction(2.25)", 0.25);
	Expect("sin(0)", 0.0);
	Expect("cos(0)", 1.0);
	Expect("log(1000)", 3.0);
	Expect("radians(180)", 3.141593);
}

static void Formulas_Players()
{
	Expect("n", 24.0, 24.0);
	Expect("x", 24.0, 24.0);
	Expect("N", 24.0, 24.0);
	Expect("n*15 + 60", 210.0, 10.0);
	Expect("n/5", 2.0, 10.0);
	Expect("(40*n)+1800", 2200.0, 10.0);
	
	// Saxton Hale's health
	float health = ParseExpr("((800*n)^1.035)+1000", Formula_BasicValue, 10.0);
	Check(FloatAbs(health - 11957.2) < 1.0, "Saxton Hale's health against 10 players: expected 11957.2, found %f", health);
}

static void Formulas_Random()
{
	for(int i; i < 50; i++)
	{
		float value = ParseExpr("random(5)", Formula_BasicValue, 0.0);
		Check(value >= 0.0 && value <= 5.0, "\"random(5)\" gave %f", value);
		
		value = ParseExpr("irandom(5)", Formula_BasicValue, 0.0);
		Check(value >= 0.0 && value <= 5.0 && value == float(RoundFloat(value)), "\"irandom(5)\" gave %f", value);
		
		value = ParseExpr("urand", Formula_BasicValue, 0.0);
		Check(value >= 0.0 && value <= 1.0, "\"urand\" gave %f", value);
	}
}
