//+------------------------------------------------------------------+
//| GoldTrendEA.mq5 - EMA20/50 with EMA200 filter + ATR trailing     |
//| Updated: fixed lot 0.01, ADX filter, spread check, daily loss CB |
//| Scaffold EA for XAUUSD M1                                         |
//+------------------------------------------------------------------+
#property copyright "scaffold"
#property version   "0.2"
#property strict

#include <Trade\Trade.mqh>
CTrade trade;

input string InpSymbol             = "";         // empty = current chart symbol
input ENUM_TIMEFRAMES InpTF       = PERIOD_M1;  // timeframe
input int    InpEMAFast           = 20;
input int    InpEMASlow           = 50;
input int    InpEMATrend          = 200;
input int    InpATRPeriod         = 14;
input double InpATRMultiplier     = 1.5;
input bool   InpUseFixedLot       = true;        // use fixed lot instead of risk-based
input double InpFixedLot          = 0.01;        // fixed lot size per trade
input double InpRiskPercent       = 1.0;         // % balance risk per trade (used if not fixed)
input int    InpMaxOrders         = 1;           // max positions
input ulong  InpMagic             = 20260712;
input int    InpSlippage          = 10;          // allowed slippage (points)
input double InpMaxSpread         = 20.0;        // max spread in points allowed to open a trade
input double InpADXThreshold      = 20.0;        // ADX threshold to consider trend strong
input double InpMaxDailyLossPct   = 5.0;         // percent of balance; stop trading if today's losses exceed this

string SymbolToTrade;
int    EMAFastHandle, EMASlowHandle, EMATrendHandle, ATRHandle, ADXHandle;

double PointSize, TickValue, TickSize;
double MinLot, MaxLot, LotStep;

int OnInit()
  {
   SymbolToTrade = (StringLen(InpSymbol) > 0) ? InpSymbol : Symbol();

   // symbol info
   PointSize = SymbolInfoDouble(SymbolToTrade,SYMBOL_POINT);
   TickValue = SymbolInfoDouble(SymbolToTrade,SYMBOL_TRADE_TICK_VALUE);
   TickSize  = SymbolInfoDouble(SymbolToTrade,SYMBOL_TRADE_TICK_SIZE);
   MinLot    = SymbolInfoDouble(SymbolToTrade,SYMBOL_VOLUME_MIN);
   MaxLot    = SymbolInfoDouble(SymbolToTrade,SYMBOL_VOLUME_MAX);
   LotStep   = SymbolInfoDouble(SymbolToTrade,SYMBOL_VOLUME_STEP);

   EMAFastHandle   = iMA(SymbolToTrade,InpTF,InpEMAFast,0,MODE_EMA,PRICE_CLOSE);
   EMASlowHandle   = iMA(SymbolToTrade,InpTF,InpEMASlow,0,MODE_EMA,PRICE_CLOSE);
   EMATrendHandle  = iMA(SymbolToTrade,InpTF,InpEMATrend,0,MODE_EMA,PRICE_CLOSE);
   ATRHandle       = iATR(SymbolToTrade,InpTF,InpATRPeriod);
   ADXHandle       = iADX(SymbolToTrade,InpTF,14); // default 14 for ADX

   if(EMAFastHandle==INVALID_HANDLE || EMASlowHandle==INVALID_HANDLE || EMATrendHandle==INVALID_HANDLE || ATRHandle==INVALID_HANDLE || ADXHandle==INVALID_HANDLE)
     {
      Print("Indicator handle creation failed");
      return(INIT_FAILED);
     }

   Print("GoldTrendEA initialized for ", SymbolToTrade);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   // nothing special
  }

void OnTick()
  {
   static datetime lastTime=0;
   // only evaluate on new bar to avoid multiple signals inside same candle
   datetime curBarTime = iTime(SymbolToTrade,InpTF,0);
   if(curBarTime==lastTime) return;
   lastTime = curBarTime;

   // basic market checks
   double spread_points = (SymbolInfoDouble(SymbolToTrade,SYMBOL_ASK) - SymbolInfoDouble(SymbolToTrade,SYMBOL_BID)) / PointSize;
   if(spread_points > InpMaxSpread)
     {
      PrintFormat("Spread too high (%.1f pts). Skipping.", spread_points);
      return;
     }

   // safety: check daily loss / circuit breaker
   if(IsDailyLossExceeded())
     {
      Print("Daily loss limit exceeded. Trading paused for today.");
      return;
     }

   double emaFast = iMA(SymbolToTrade,InpTF,InpEMAFast,0,MODE_EMA,PRICE_CLOSE,0);
   double emaSlow = iMA(SymbolToTrade,InpTF,InpEMASlow,0,MODE_EMA,PRICE_CLOSE,0);
   double emaTrend= iMA(SymbolToTrade,InpTF,InpEMATrend,0,MODE_EMA,PRICE_CLOSE,0);
   double atr     = iATR(SymbolToTrade,InpTF,InpATRPeriod,0);
   double adx     = iADX(SymbolToTrade,InpTF,14,MODE_MAIN,0);

   double emaFastPrev = iMA(SymbolToTrade,InpTF,InpEMAFast,0,MODE_EMA,PRICE_CLOSE,1);
   double emaSlowPrev = iMA(SymbolToTrade,InpTF,InpEMASlow,0,MODE_EMA,PRICE_CLOSE,1);

   bool bullishCross = (emaFastPrev <= emaSlowPrev) && (emaFast > emaSlow);
   bool bearishCross = (emaFastPrev >= emaSlowPrev) && (emaFast < emaSlow);

   double price = SymbolInfoDouble(SymbolToTrade,SYMBOL_BID);
   bool trendBull = (emaFast > emaTrend) && (emaSlow > emaTrend) && (price > emaTrend);
   bool trendBear = (emaFast < emaTrend) && (emaSlow < emaTrend) && (price < emaTrend);

   int openPosCount = CountPositions();

   // ADX filter to avoid sideway signals
   if(adx < InpADXThreshold)
     {
      PrintFormat("ADX too low (%.2f). Skip new entries.", adx);
     }
   else
     {
      if(openPosCount < InpMaxOrders)
        {
         if(bullishCross && trendBull)
            TryOpenPosition(ORDER_TYPE_BUY,atr);
         else if(bearishCross && trendBear)
            TryOpenPosition(ORDER_TYPE_SELL,atr);
        }
     }

   ManagePositions(atr);
  }

//------------------------ helpers -----------------------------------
int CountPositions()
  {
   int cnt=0;
   for(int i=0;i<PositionsTotal();i++)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket==0) continue;
      if(!PositionSelectByTicket(ticket)) continue;
      string sym = PositionGetString(POSITION_SYMBOL);
      long magic = PositionGetInteger(POSITION_MAGIC);
      if(StringCompare(sym,SymbolToTrade)==0 && magic==InpMagic) cnt++;
     }
   return cnt;
  }

void TryOpenPosition(const ENUM_ORDER_TYPE orderType,double atr)
  {
   double ask = SymbolInfoDouble(SymbolToTrade,SYMBOL_ASK);
   double bid = SymbolInfoDouble(SymbolToTrade,SYMBOL_BID);
   double price = (orderType==ORDER_TYPE_BUY) ? ask : bid;

   double sl_price=0;
   if(orderType==ORDER_TYPE_BUY)
      sl_price = price - atr * InpATRMultiplier;
   else
      sl_price = price + atr * InpATRMultiplier;

   double lot = InpUseFixedLot ? InpFixedLot : CalculateLotFromRisk(MathAbs(price - sl_price));

   // enforce fixed cap and broker limits
   if(lot < MinLot) { Print("Lot below min, skip trade"); return; }
   if(lot > MaxLot) lot = MaxLot;
   lot = NormalizeLot(lot);

   trade.SetExpertMagicNumber(InpMagic);
   bool res=false;
   if(orderType==ORDER_TYPE_BUY)
      res = trade.Buy(lot,SymbolToTrade,0,sl_price,0,NULL,InpSlippage);
   else
      res = trade.Sell(lot,SymbolToTrade,0,sl_price,0,NULL,InpSlippage);

   if(res)
     PrintFormat("Opened %s %.2f %s (SL %.5f)", EnumToString(orderType), lot, SymbolToTrade, sl_price);
   else
     PrintFormat("Open order failed: %d - %s", trade.ResultRetcode(), trade.ResultComment());
  }


double CalculateLotFromRisk(double stop_distance)
  {
   // fallback: if tick/tickvalue missing, return MinLot
   if(TickSize<=0 || TickValue<=0 || stop_distance<=0) return(MinLot);

   double ticks = stop_distance / TickSize;
   double loss_per_lot = ticks * TickValue; // approximate loss per 1 lot
   if(loss_per_lot<=0) return(MinLot);

   double risk_amount = AccountInfoDouble(ACCOUNT_BALANCE) * InpRiskPercent / 100.0;
   double raw_lot = risk_amount / loss_per_lot;

   double lot = MathFloor(raw_lot / LotStep) * LotStep;
   lot = MathMax(lot, MinLot);
   lot = MathMin(lot, MaxLot);
   return(NormalizeLot(lot));
  }


double NormalizeLot(double lot)
  {
   int steps = (int)MathRound(lot / LotStep);
   return(steps * LotStep);
  }

void ManagePositions(double atr)
  {
   for(int i=0;i<PositionsTotal();i++)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket==0) continue;
      if(!PositionSelectByTicket(ticket)) continue;

      string sym = PositionGetString(POSITION_SYMBOL);
      long magic = PositionGetInteger(POSITION_MAGIC);
      if(StringCompare(sym,SymbolToTrade)!=0 || magic!=InpMagic) continue;

      double pos_price = PositionGetDouble(POSITION_PRICE_OPEN);
      double pos_sl    = PositionGetDouble(POSITION_SL);
      double pos_tp    = PositionGetDouble(POSITION_TP);
      long   type      = (long)PositionGetInteger(POSITION_TYPE);

      double new_sl = pos_sl;
      if(type==POSITION_TYPE_BUY)
        {
         double desired_sl = SymbolInfoDouble(SymbolToTrade,SYMBOL_BID) - atr * InpATRMultiplier;
         // only move SL up (closer to current price) and never below entry
         if(desired_sl > pos_sl && desired_sl > pos_price + PointSize*10)
            new_sl = desired_sl;
        }
      else if(type==POSITION_TYPE_SELL)
        {
         double desired_sl = SymbolInfoDouble(SymbolToTrade,SYMBOL_ASK) + atr * InpATRMultiplier;
         if(desired_sl < pos_sl && desired_sl < pos_price - PointSize*10)
            new_sl = desired_sl;
        }

      if(new_sl != pos_sl)
        {
         bool mod = trade.PositionModify(ticket,new_sl,pos_tp);
         if(mod) PrintFormat("Modified SL for ticket %I64u -> %.5f", ticket, new_sl);
         else PrintFormat("Failed to modify SL: %d - %s", trade.ResultRetcode(), trade.ResultComment());
        }
     }
  }

// Evaluate today's closed P/L and decide if daily loss exceeded
bool IsDailyLossExceeded()
  {
   // select history for last 24 hours
   datetime now = TimeCurrent();
   datetime from = now - 24*60*60;
   if(!HistorySelect(from, now)) return(false);

   double profit=0.0;
   int deals = HistoryDealsTotal();
   for(int i=0;i<deals;i++)
     {
      ulong deal_ticket = HistoryDealGetTicket(i);
      if(deal_ticket==0) continue;
      double deal_profit = HistoryDealGetDouble(deal_ticket, DEAL_PROFIT);
      profit += deal_profit;
     }

   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double daily_loss_pct = 0.0;
   if(profit < 0)
      daily_loss_pct = (-profit) / balance * 100.0;

   if(daily_loss_pct >= InpMaxDailyLossPct) return(true);
   return(false);
  }

// get enum string helper
string EnumToString(long orderType)
  {
   switch(orderType)
     {
      case ORDER_TYPE_BUY: return "BUY";
      case ORDER_TYPE_SELL: return "SELL";
      default: return "UNKNOWN";
     }
  }

//+------------------------------------------------------------------+
