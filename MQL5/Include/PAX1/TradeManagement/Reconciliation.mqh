#ifndef PAX1_RECONCILIATION
#define PAX1_RECONCILIATION

struct PaxPositionRef
{
   ulong identifier;
   string symbol;
   string setup_id;
};

struct PaxOrderRef
{
   ulong ticket;
   string symbol;
   string setup_id;
};

interface IPaxReconciler
{
   bool ReadPositions(PaxPositionRef &positions[]);
   bool ReadPendingOrders(PaxOrderRef &orders[]);
};

#endif
