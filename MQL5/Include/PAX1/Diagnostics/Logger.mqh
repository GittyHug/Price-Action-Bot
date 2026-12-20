#ifndef PAX1_LOGGER
#define PAX1_LOGGER
#include "../Core/Configuration.mqh"

string PaxCsvCell(string value)
{
   StringReplace(value,"\"","\"\"");
   return "\"" + value + "\"";
}

void PaxDiagnostic(const datetime timestamp,const string symbol,const ENUM_TIMEFRAMES timeframe,
                   const string component,const string code,const string severity,
                   const string measurements,const string reason)
{
   const string row = "PAX1," + IntegerToString((long)timestamp) + "," + PaxCsvCell(symbol) +
                      "," + EnumToString(timeframe) + "," + PaxCsvCell(component) +
                      "," + PaxCsvCell(code) + "," + PaxCsvCell(severity) +
                      "," + PaxCsvCell(measurements) + "," + PaxCsvCell(reason) +
                      "," + PAX1_CONFIG_VERSION;
   Print(row);
}

#endif
