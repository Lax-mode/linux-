//+------------------------------------------------------------------+
//|                                    MT4_Trading_Script_Optimized.mq4 |
//|                                  Copyright 2024, Optimized Version |
//|                                             https://www.yourwebsite.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024"
#property link      "https://www.yourwebsite.com"
#property version   "1.10"
#property strict

//--- 输入参数
input int    StopLossPoints = 0;        // 止损点数 (0=无止损)
input int    TakeProfitPoints = 150;    // 止盈点数 (0=无止盈)
input double LotSize = 0.1;             // 交易手数
input int    Slippage = 3;              // 滑点
input string OrderComment = "150TP Script"; // 订单注释

//+------------------------------------------------------------------+
//| 自定义消息框函数 - 将按钮改为涨/跌 |
//+------------------------------------------------------------------+
int CustomMessageBox(string text, string caption = "", int flags = 0)
{
   // 由于MT4不支持直接修改按钮文字，我们通过消息内容来提示
   return MessageBox(text + "\n\n请选择:\n确定 = 涨(多单)\n取消 = 跌(空单)", 
                     caption, MB_OKCANCEL | MB_ICONQUESTION | flags);
}

//+------------------------------------------------------------------+
//| 验证输入参数 |
//+------------------------------------------------------------------+
bool ValidateInputs()
{
   // 验证手数
   if(LotSize <= 0)
   {
      MessageBox("错误: 交易手数必须大于0!", "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   double minLot = MarketInfo(Symbol(), MODE_MINLOT);
   double maxLot = MarketInfo(Symbol(), MODE_MAXLOT);
   double lotStep = MarketInfo(Symbol(), MODE_LOTSTEP);
   
   if(LotSize < minLot || LotSize > maxLot)
   {
      MessageBox(StringFormat("错误: 交易手数必须在 %g 到 %g 之间!", minLot, maxLot), 
                 "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   // 验证手数步长
   if(MathMod(LotSize, lotStep) != 0)
   {
      MessageBox(StringFormat("错误: 交易手数必须是 %g 的倍数!", lotStep), 
                 "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   // 验证止损止盈
   if(StopLossPoints < 0)
   {
      MessageBox("错误: 止损点数不能为负数!", "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   if(TakeProfitPoints < 0)
   {
      MessageBox("错误: 止盈点数不能为负数!", "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   // 验证滑点
   if(Slippage < 0)
   {
      MessageBox("错误: 滑点不能为负数!", "参数错误", MB_OK | MB_ICONERROR);
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 计算止损价格 |
//+------------------------------------------------------------------+
double CalculateStopLoss(int orderType, double openPrice)
{
   if(StopLossPoints <= 0) return 0;
   
   double point = Point;
   double stopLoss = 0;
   
   if(orderType == OP_BUY)
   {
      stopLoss = openPrice - StopLossPoints * point;
      // 检查止损是否在最小距离内
      double minStopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * point;
      if(openPrice - stopLoss < minStopLevel)
      {
         stopLoss = openPrice - minStopLevel;
         Alert("警告: 止损已调整为最小距离 ", DoubleToStr((openPrice - stopLoss) / point, 0), " 点");
      }
   }
   else if(orderType == OP_SELL)
   {
      stopLoss = openPrice + StopLossPoints * point;
      // 检查止损是否在最小距离内
      double minStopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * point;
      if(stopLoss - openPrice < minStopLevel)
      {
         stopLoss = openPrice + minStopLevel;
         Alert("警告: 止损已调整为最小距离 ", DoubleToStr((stopLoss - openPrice) / point, 0), " 点");
      }
   }
   
   return NormalizeDouble(stopLoss, Digits);
}

//+------------------------------------------------------------------+
//| 计算止盈价格 |
//+------------------------------------------------------------------+
double CalculateTakeProfit(int orderType, double openPrice)
{
   if(TakeProfitPoints <= 0) return 0;
   
   double point = Point;
   double takeProfit = 0;
   
   if(orderType == OP_BUY)
   {
      takeProfit = openPrice + TakeProfitPoints * point;
      // 检查止盈是否在最小距离内
      double minStopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * point;
      if(takeProfit - openPrice < minStopLevel)
      {
         takeProfit = openPrice + minStopLevel;
         Alert("警告: 止盈已调整为最小距离 ", DoubleToStr((takeProfit - openPrice) / point, 0), " 点");
      }
   }
   else if(orderType == OP_SELL)
   {
      takeProfit = openPrice - TakeProfitPoints * point;
      // 检查止盈是否在最小距离内
      double minStopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * point;
      if(openPrice - takeProfit < minStopLevel)
      {
         takeProfit = openPrice - minStopLevel;
         Alert("警告: 止盈已调整为最小距离 ", DoubleToStr((openPrice - takeProfit) / point, 0), " 点");
      }
   }
   
   return NormalizeDouble(takeProfit, Digits);
}

//+------------------------------------------------------------------+
//| 格式化订单信息字符串 |
//+------------------------------------------------------------------+
string FormatOrderInfo(string symbol, int orderType, double lotSize, 
                       double openPrice, double sl, double tp)
{
   string orderTypeText = (orderType == OP_BUY) ? "涨(多单)" : "跌(空单)";
   string info = StringFormat(
      "交易品种: %s\n" +
      "方向: %s\n" +
      "手数: %s\n" +
      "开仓价: %s\n",
      symbol, orderTypeText, DoubleToStr(lotSize, 2), DoubleToStr(openPrice, Digits));
   
   if(tp > 0)
      info += StringFormat("止盈: %s (%d 点)\n", DoubleToStr(tp, Digits), TakeProfitPoints);
   else
      info += "止盈: 无\n";
   
   if(sl > 0)
      info += StringFormat("止损: %s (%d 点)\n", DoubleToStr(sl, Digits), StopLossPoints);
   else
      info += "止损: 无\n";
   
   return info;
}

//+------------------------------------------------------------------+
//| 脚本主函数 |
//+------------------------------------------------------------------+
void OnStart()
{
   // 检查自动交易是否启用
   if(!IsTradeAllowed())
   {
      MessageBox("请启用自动交易功能!", "错误", MB_OK | MB_ICONERROR);
      return;
   }
   
   // 验证输入参数
   if(!ValidateInputs())
   {
      return;
   }
   
   // 刷新市场数据
   RefreshRates();
   
   string symbol = Symbol();
   double ask = Ask;
   double bid = Bid;
   
   // 使用自定义消息框，按钮提示为涨/跌
   int result = CustomMessageBox("请选择开仓方向", "开仓选择");
   
   int order_type;
   double open_price;
   string orderTypeText;
   
   if(result == IDOK)  // 确定按钮 = 涨
   {
      order_type = OP_BUY;
      open_price = ask;
      orderTypeText = "涨(多单)";
   }
   else if(result == IDCANCEL)  // 取消按钮 = 跌
   {
      order_type = OP_SELL;
      open_price = bid;
      orderTypeText = "跌(空单)";
   }
   else  // 其他情况（如关闭窗口）则退出
   {
      return;
   }
   
   // 计算止损止盈价格
   double sl = CalculateStopLoss(order_type, open_price);
   double tp = CalculateTakeProfit(order_type, open_price);
   
   // 格式化订单信息
   string orderInfo = FormatOrderInfo(symbol, order_type, LotSize, open_price, sl, tp);
   
   // 确认开仓
   if(MessageBox("是否开立" + orderTypeText + "?\n\n" + orderInfo, 
                 "确认开仓", MB_YESNO | MB_ICONQUESTION) == IDNO)
   {
      return;
   }
   
   // 再次刷新市场数据以确保价格最新
   RefreshRates();
   
   // 更新开仓价格（可能已变化）
   if(order_type == OP_BUY)
      open_price = Ask;
   else
      open_price = Bid;
   
   // 重新计算止损止盈（基于最新价格）
   sl = CalculateStopLoss(order_type, open_price);
   tp = CalculateTakeProfit(order_type, open_price);
   
   // 规范化手数
   double normalizedLot = NormalizeDouble(LotSize, 2);
   
   // 直接开仓并设置止损止盈（优化：一次完成，不需要修改订单）
   int ticket = OrderSend(symbol, order_type, normalizedLot, open_price, 
                          Slippage, sl, tp, OrderComment, 0, 0, 
                          (order_type == OP_BUY) ? clrBlue : clrRed);
   
   if(ticket > 0)
   {
      Alert("开仓成功! ", orderTypeText, " 订单号: ", ticket);
      Print("订单详情: ", orderInfo);
   }
   else
   {
      int error = GetLastError();
      string errorMsg = StringFormat("开仓失败! 错误代码: %d\n", error);
      
      // 提供更详细的错误信息
      switch(error)
      {
         case 130: errorMsg += "无效的止损或止盈"; break;
         case 131: errorMsg += "无效的交易量"; break;
         case 134: errorMsg += "账户资金不足"; break;
         case 135: errorMsg += "价格已变化，请重试"; break;
         case 136: errorMsg += "没有报价"; break;
         case 137: errorMsg += "经纪商正在处理订单"; break;
         case 138: errorMsg += "重新报价"; break;
         case 139: errorMsg += "订单被锁定"; break;
         case 141: errorMsg += "订单过多"; break;
         case 145: errorMsg += "交易被禁止"; break;
         case 146: errorMsg += "交易子系统繁忙"; break;
         default: errorMsg += "未知错误"; break;
      }
      
      MessageBox(errorMsg, "开仓失败", MB_OK | MB_ICONERROR);
      Alert(errorMsg);
   }
}

//+------------------------------------------------------------------+
