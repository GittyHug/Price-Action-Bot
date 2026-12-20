#property description "PA-X1 native assertions for the MT5 Strategy Tester"

#include "../Include/PAX1/Diagnostics/SelfTestSuite.mqh"

int OnInit()
{
   if(!MQLInfoInteger(MQL_TESTER))
      return INIT_PARAMETERS_INCORRECT;
   return PaxRunSelfTests() == 0 ? INIT_SUCCEEDED : INIT_FAILED;
}
