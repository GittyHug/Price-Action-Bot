#ifndef PAX1_STATE
#define PAX1_STATE
#include "../TradeManagement/Reconciliation.mqh"

struct PaxProcessedBar
{
   string symbol;
   ENUM_TIMEFRAMES timeframe;
   datetime bar;
};

struct PaxRecoveryState
{
   uint schema_version;
   string processed_setup_ids[];
   PaxProcessedBar processed_bars[];
   string strategy_state;
   string session_state;
   string lockout_reason;
   datetime equity_day;
   double daily_equity_reference;
   double peak_equity_reference;
   PaxPositionRef positions[];
   PaxOrderRef pending_orders[];
};

interface IPaxStateStore
{
   // Scope includes broker, account, deployment and mode. Revision is a CAS token.
   bool Load(const string scope,PaxRecoveryState &state,ulong &revision);
   bool Commit(const string scope,const PaxRecoveryState &state,const ulong expected_revision);
};

// Versioned cursor codec. This is the only implemented state serialization.
string PaxEncodeCursor(const datetime bar)
{
   return StringFormat("1|%I64d",(long)bar);
}

bool PaxDecodeCursor(const string record,datetime &bar)
{
   if(StringSubstr(record,0,2) != "1|")
      return false;
   const long parsed = StringToInteger(StringSubstr(record,2));
   // MQL5 datetime range ends at 3000-12-31. Require canonical encoding.
   if(parsed < 0 || parsed > 32535215999 || record != PaxEncodeCursor((datetime)parsed))
      return false;
   bar = (datetime)parsed;
   return true;
}

#endif
