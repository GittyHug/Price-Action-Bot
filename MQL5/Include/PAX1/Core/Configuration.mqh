#ifndef PAX1_CONFIGURATION
#define PAX1_CONFIGURATION

#define PAX1_VERSION "0.2.0"
#define PAX1_CONFIG_VERSION "1"

enum PaxMode { DISABLED, OBSERVATION, SHADOW, BACKTEST, DEMO };

struct PaxSession
{
   int broker_utc_minutes;
   int session_utc_minutes;
   int start_minute;
   int end_minute;
};

struct PaxConfig
{
   PaxMode mode;
   int max_tick_age_seconds;
   PaxSession session;
};

bool PaxValidateConfig(const PaxConfig &config)
{
   return config.mode >= DISABLED && config.mode <= DEMO &&
          config.max_tick_age_seconds > 0 && config.max_tick_age_seconds <= 3600 &&
          MathAbs(config.session.broker_utc_minutes) <= 840 &&
          MathAbs(config.session.session_utc_minutes) <= 840 &&
          config.session.start_minute >= 0 && config.session.start_minute < 1440 &&
          config.session.end_minute >= 0 && config.session.end_minute < 1440;
}

bool PaxModeAvailable(const PaxMode mode,const bool tester)
{
   return mode == DISABLED || mode == OBSERVATION || mode == SHADOW ||
          (mode == BACKTEST && tester);
}

bool PaxInSession(const datetime server_time,const PaxSession &session)
{
   long minute = ((long)server_time / 60 + session.session_utc_minutes -
                  session.broker_utc_minutes) % 1440;
   minute = (minute + 1440) % 1440;
   if(session.start_minute == session.end_minute)
      return true;
   if(session.start_minute < session.end_minute)
      return minute >= session.start_minute && minute < session.end_minute;
   return minute >= session.start_minute || minute < session.end_minute;
}

#endif
