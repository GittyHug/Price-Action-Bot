#ifndef PAX1_RISK_POLICY
#define PAX1_RISK_POLICY

// Percentage points: 0.10 represents 0.10%, or a fraction of 0.001.
struct PaxRiskPolicy
{
   double trade_percent;
   double aggregate_percent;
   double daily_loss_percent;
   double peak_drawdown_percent;
   int max_positions;
   int max_symbol_positions;
};

bool PaxRiskPercent(const double value,const double ceiling)
{
   return MathIsValidNumber(value) && value > 0.0 && value <= ceiling;
}

bool PaxValidateRisk(const PaxRiskPolicy &risk)
{
   return PaxRiskPercent(risk.trade_percent,0.10) &&
          PaxRiskPercent(risk.aggregate_percent,0.50) &&
          PaxRiskPercent(risk.daily_loss_percent,1.00) &&
          PaxRiskPercent(risk.peak_drawdown_percent,5.00) &&
          risk.trade_percent <= risk.aggregate_percent &&
          risk.daily_loss_percent <= risk.peak_drawdown_percent &&
          risk.max_positions >= 1 && risk.max_positions <= 3 &&
          risk.max_symbol_positions == 1;
}

#endif
