#ifndef PAX1_STRATEGY
#define PAX1_STRATEGY
#include "../MarketData/Feed.mqh"
#include "../SignalEngine/Proposal.mqh"

interface IPaxStrategy
{
   PaxStrategyId Id();
   // Each strategy provides its own evaluator. Empty proposals are valid.
   bool Evaluate(const string symbol,const PaxSnapshot &snapshot,const PaxMarketEvent &events[],
                 const PaxRegimeAssessment &regime,TradeProposal &proposals[]);
};

#endif
